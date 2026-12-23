/*
 * SPDX-License-Identifier: GPL-2.0-only
 *
 * FacetimeHD camera driver
 *
 * Copyright (C) 2015 Sven Schnelle <svens@stackframe.org>
 *
 */

#include <linux/kernel.h>
#include <linux/string.h>
#include <linux/spinlock.h>
#include <linux/sched.h>
#include <linux/wait.h>
#include <linux/delay.h>
#include <linux/version.h>
#include <linux/videodev2.h>
#include <media/v4l2-dev.h>
#include <media/v4l2-ioctl.h>
#include <media/v4l2-ctrls.h>
#include <media/v4l2-event.h>
#include <media/videobuf2-dma-sg.h>
#include "fthd_drv.h"
#include "fthd_hw.h"
#include "fthd_isp.h"
#include "fthd_ringbuf.h"
#include "fthd_buffer.h"

#define FTHD_MAX_WIDTH 1280
#define FTHD_MAX_HEIGHT 720
#define FTHD_MIN_WIDTH 320
#define FTHD_MIN_HEIGHT 240
#define FTHD_NUM_FORMATS 2 /* NV16 is disabled for now */

#if LINUX_VERSION_CODE < KERNEL_VERSION(5, 7, 0)
# define VFL_TYPE_VIDEO VFL_TYPE_GRABBER
#endif

static int fthd_buffer_queue_setup(
    struct vb2_queue *vq,
#if LINUX_VERSION_CODE < KERNEL_VERSION(4,4,0)
    const struct v4l2_format *fmt,
#endif
#if !(LINUX_VERSION_CODE >= KERNEL_VERSION(4,5,0))
    const void *parg,
#endif
    unsigned int *nbuffers,
    unsigned int *nplanes,
    unsigned int sizes[],
#if LINUX_VERSION_CODE >= KERNEL_VERSION(4,8,0)
    struct device *alloc_devs[]
#else
    void *alloc_ctxs[]
#endif
) {

	struct fthd_private *dev_priv = vb2_get_drv_priv(vq);
	unsigned int sizeimage = dev_priv->fmt.fmt.sizeimage;
	unsigned long slots = 4096;	/* pages the camera IOMMU can map */
	unsigned int have = 0, max;
	int i;

	if (*nplanes) {
		/* CREATE_BUFS: on top of the buffers already there */
		if (*nplanes != 1 || sizes[0] < sizeimage)
			return -EINVAL;
		have = vb2_get_num_buffers(vq);
		for (i = 0; i < FTHD_BUFFERS; i++)
			if (dev_priv->h2t_bufs[i].plane[0])
				slots -= min_t(unsigned long, slots, dev_priv->h2t_bufs[i].plane[0]->size);
	} else {
		*nplanes = 1;
		sizes[0] = sizeimage;
	}
	alloc_devs[0] = &dev_priv->pdev->dev;

	/* one page more: a USERPTR buffer may start inside a page */
	max = have >= FTHD_BUFFERS ? 0 :
	      min_t(unsigned long, FTHD_BUFFERS - have, slots / (PAGE_ALIGN(sizes[0]) / PAGE_SIZE + 1));
	if (!have)
		*nbuffers = max(*nbuffers, 2U);
	*nbuffers = min(*nbuffers, max);
	if (!*nbuffers || (!have && *nbuffers < 2))
		return -ENOMEM;
	pr_debug("using %d buffers\n", *nbuffers);

	return 0;
}

/* Undo the setup of a buffer. Called with power_lock held. */
static void fthd_ctx_release(struct fthd_private *dev_priv, struct h2t_buf_ctx *ctx)
{
	int i;

	ctx->state = BUF_FREE;
	ctx->vb = NULL;
	/* the descriptor lives in the camera memory: it exists only while powered */
	isp_mem_destroy(ctx->dma_desc_obj);
	ctx->dma_desc_obj = NULL;
	for (i = 0; i < ARRAY_SIZE(ctx->plane); i++) {
		iommu_free(dev_priv, ctx->plane[i]);
		ctx->plane[i] = NULL;
	}
}

/*
 * Give a buffer back to vb2, once: the frame interrupt, stream stop and system suspend can
 * all get here for the same buffer.
 */
void fthd_ctx_done(struct fthd_private *dev_priv, struct h2t_buf_ctx *ctx, enum vb2_buffer_state state)
{
	struct vb2_buffer *vb = NULL;
	unsigned long flags;

	spin_lock_irqsave(&dev_priv->buf_lock, flags);
	if (ctx->state == BUF_HW_QUEUED || ctx->state == BUF_DRV_QUEUED) {
		ctx->state = BUF_ALLOC;
		vb = ctx->vb;
	}
	spin_unlock_irqrestore(&dev_priv->buf_lock, flags);
	if (!vb)
		return;

	if (state == VB2_BUF_STATE_DONE) {
		struct vb2_v4l2_buffer *vbuf = to_vb2_v4l2_buffer(vb);

		/*
		 * The queue advertises V4L2_BUF_FLAG_TIMESTAMP_MONOTONIC but no
		 * timestamp, sequence or field was ever set: every frame had
		 * timestamp 0, so GStreamer/PipeWire (GNOME Snapshot) showed
		 * the first frame and dropped all the following ones as late.
		 */
		vb->timestamp = ktime_get_ns();
		vbuf->sequence = dev_priv->sequence++;
		vbuf->field = V4L2_FIELD_NONE;
	}
	vb2_buffer_done(vb, state);
}

static void fthd_buffer_cleanup(struct vb2_buffer *vb)
{
	struct fthd_private *dev_priv = vb2_get_drv_priv(vb->vb2_queue);
	struct h2t_buf_ctx *ctx = NULL;
	int i;

	pr_debug("%p\n", vb);
	for(i = 0; i < FTHD_BUFFERS; i++) {
		if (dev_priv->h2t_bufs[i].vb == vb) {
			ctx = dev_priv->h2t_bufs + i;
			break;
		};
	}
	if (!ctx || ctx->state == BUF_FREE)
		return;

	mutex_lock(&dev_priv->power_lock);
	fthd_ctx_release(dev_priv, ctx);
	mutex_unlock(&dev_priv->power_lock);
}

/*
 * Called with power_lock held, right after a power-up: recreate in the new camera memory
 * the descriptors of the buffers the application already has, and reprogram the IOMMU.
 */
int fthd_buffers_rebind(struct fthd_private *dev_priv)
{
	struct h2t_buf_ctx *ctx;
	int i, p;

	for (i = 0; i < FTHD_BUFFERS; i++) {
		ctx = dev_priv->h2t_bufs + i;
		if (ctx->state == BUF_FREE || !ctx->vb)
			continue;
		ctx->dma_desc_obj = isp_mem_create(dev_priv, FTHD_MEM_BUFFER, 0x180);
		if (!ctx->dma_desc_obj)
			return -ENOMEM;
		for (p = 0; p < dev_priv->fmt.planes; p++)
			if (ctx->plane[p])
				fthd_iommu_program(dev_priv, ctx->plane[p],
						   vb2_dma_sg_plane_desc(ctx->vb, p));
	}
	return 0;
}

/* Called with power_lock held at power-off: the camera memory (and the descriptors) is gone. */
void fthd_buffers_forget(struct fthd_private *dev_priv)
{
	int i;

	for (i = 0; i < FTHD_BUFFERS; i++)
		dev_priv->h2t_bufs[i].dma_desc_obj = NULL;
}

static int fthd_send_h2t_buffer(struct fthd_private *dev_priv, struct h2t_buf_ctx *ctx)
{
	u32 entry;
	int ret;

	/* the descriptor exists only while the camera is powered */
	if (!ctx->dma_desc_obj)
		return -ENODEV;

	pr_debug("sending buffer %p size %ld, ctx %p\n", ctx->vb, sizeof(ctx->dma_desc_list), ctx);
	FTHD_S2_MEMCPY_TOIO(ctx->dma_desc_obj->offset, &ctx->dma_desc_list, sizeof(ctx->dma_desc_list));
	ret = fthd_channel_ringbuf_send(dev_priv, dev_priv->channel_buf_h2t,
					ctx->dma_desc_obj->offset, 0x180, 0x30000000, &entry);

	if (ret) {
		pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);
		return ret;
	}
	return fthd_channel_wait_ready(dev_priv, dev_priv->channel_buf_h2t, entry, 2000);
}

static void fthd_buffer_queue(struct vb2_buffer *vb)
{
	struct fthd_private *dev_priv = vb2_get_drv_priv(vb->vb2_queue);
	struct dma_descriptor_list *list;
	struct h2t_buf_ctx *ctx = NULL;

	int i;
	pr_debug("vb = %p\n", vb);
	for(i = 0; i < FTHD_BUFFERS; i++) {
		if (dev_priv->h2t_bufs[i].vb == vb) {
			ctx = dev_priv->h2t_bufs + i;
			break;
		};
	}

	if (!ctx)
		return;

	if (ctx->state != BUF_ALLOC)
		return;

	/*
	 * Not vb2_queue->streaming: vb2 sets it at STREAMON even when no buffer is queued yet, and
	 * the camera is started (and powered) only by the first QBUF after that.
	 */
	if (!dev_priv->streaming) {
		ctx->state = BUF_DRV_QUEUED;
	} else {
		list = &ctx->dma_desc_list;
		list->field0 = 1;
		ctx->state = BUF_HW_QUEUED;
		wmb();
		pr_debug("%d: field0: %d, count %d, pool %d, addr0 0x%08x, addr1 0x%08x tag 0x%08llx vb = %p\n", i, list->field0,
			 list->desc[0].count, list->desc[0].pool, list->desc[0].addr0, list->desc[0].addr1, list->desc[0].tag, ctx->vb);

		if (fthd_send_h2t_buffer(dev_priv, ctx))
			fthd_ctx_done(dev_priv, ctx, VB2_BUF_STATE_ERROR);
	}
	return;
}

static int fthd_buffer_prepare(struct vb2_buffer *vb)
{
	struct fthd_private *dev_priv = vb2_get_drv_priv(vb->vb2_queue);
	struct sg_table *sgtable;
	struct h2t_buf_ctx *ctx = NULL;
	struct dma_descriptor_list *dma_list;
	int i;

	pr_debug("%p\n", vb);
	/* never let the camera write a frame larger than the buffer */
	if (vb2_plane_size(vb, 0) < dev_priv->fmt.fmt.sizeimage)
		return -EINVAL;

	/* the entry this buffer already has, or a free one */
	for(i = 0; i < FTHD_BUFFERS; i++) {
		if (dev_priv->h2t_bufs[i].vb == vb) {
			ctx = dev_priv->h2t_bufs + i;
			break;
		}
		if (!ctx && dev_priv->h2t_bufs[i].state == BUF_FREE)
			ctx = dev_priv->h2t_bufs + i;
	}

	if (!ctx)
		return -ENOBUFS;

	if (ctx->state == BUF_FREE) {
		pr_debug("allocating new entry\n");
		mutex_lock(&dev_priv->power_lock);
		/* camera off: descriptor and IOMMU are set up at power-up (fthd_buffers_rebind) */
		ctx->dma_desc_obj = NULL;
		if (dev_priv->powered) {
			ctx->dma_desc_obj = isp_mem_create(dev_priv, FTHD_MEM_BUFFER, 0x180);
			if (!ctx->dma_desc_obj) {
				mutex_unlock(&dev_priv->power_lock);
				return -ENOMEM;
			}
		}

		ctx->vb = vb;
		ctx->state = BUF_ALLOC;

		for(i = 0; i < dev_priv->fmt.planes; i++) {
		  sgtable = vb2_dma_sg_plane_desc(vb, i);
		  ctx->plane[i] = iommu_allocate_sgtable(dev_priv, sgtable);
		  if(!ctx->plane[i]) {
			  fthd_ctx_release(dev_priv, ctx);
			  mutex_unlock(&dev_priv->power_lock);
			  return -ENOMEM;
		  }
		}
		mutex_unlock(&dev_priv->power_lock);
	}

	vb2_set_plane_payload(vb, 0, dev_priv->fmt.fmt.sizeimage);

	dma_list = &ctx->dma_desc_list;
	memset(dma_list, 0, 0x180);

	dma_list->field0 = 1;
	dma_list->count = 1;
	dma_list->desc[0].count = 1;
	dma_list->desc[0].pool = 0x02;
	dma_list->desc[0].addr0 = ((ctx->plane[0]->offset << 12) | 0xc0000000) + ctx->plane[0]->byte_offset;

	if (dev_priv->fmt.planes >= 2)
		dma_list->desc[0].addr1 = ((ctx->plane[1]->offset << 12) | 0xc0000000) + ctx->plane[1]->byte_offset;
	if (dev_priv->fmt.planes >= 3)
		dma_list->desc[0].addr2 = ((ctx->plane[2]->offset << 12) | 0xc0000000) + ctx->plane[2]->byte_offset;

	dma_list->desc[0].tag = (u64)ctx;
	init_waitqueue_head(&ctx->wq);
	return 0;
}

void fthd_buffer_return_handler(struct fthd_private *dev_priv, u32 offset, int size)
{
	struct dma_descriptor_list list;
	struct h2t_buf_ctx *ctx;
	int i, j;

	FTHD_S2_MEMCPY_FROMIO(&list, offset, sizeof(list));

	/* the list comes from the camera: neither the count nor the tag is trusted */
	for(i = 0; i < min_t(u32, list.count, ARRAY_SIZE(list.desc)); i++) {
		ctx = NULL;
		for (j = 0; j < FTHD_BUFFERS; j++)
			if (list.desc[i].tag == (u64)(dev_priv->h2t_bufs + j))
				ctx = dev_priv->h2t_bufs + j;
		if (!ctx) {
			dev_warn_ratelimited(&dev_priv->pdev->dev,
					     "the firmware returned an unknown buffer\n");
			continue;
		}
		pr_debug("%d: field0: %d, count %d, pool %d, addr0 0x%08x, addr1 0x%08x tag 0x%08llx vb = %p, ctx = %p\n", i, list.field0,
			 list.desc[i].count, list.desc[i].pool, list.desc[i].addr0, list.desc[i].addr1, list.desc[i].tag, ctx->vb, ctx);

		fthd_ctx_done(dev_priv, ctx, VB2_BUF_STATE_DONE);
	}
}

static int fthd_start_streaming(struct vb2_queue *vq, unsigned int count)
{
	struct fthd_private *dev_priv = vb2_get_drv_priv(vq);
	struct h2t_buf_ctx *ctx;
	int i, ret;

	pr_debug("count = %d\n", count);
	/* camera powered (runtime PM) and firmware, set file, buffers ready */
	ret = fthd_stream_get(dev_priv);
	if (ret)
		goto fail;

	dev_priv->sequence = 0;
	ret = fthd_start_channel(dev_priv, 0);
	if (ret) {
		fthd_stream_put(dev_priv);
		goto fail;
	}
	dev_priv->streaming = true;
	/* brightness, contrast...: values set while the camera was off are applied now */
	v4l2_ctrl_handler_setup(&dev_priv->v4l2_ctrl_handler);

	for (i = 0; i < FTHD_BUFFERS; i++) {
		ctx = dev_priv->h2t_bufs + i;
		if (ctx->state != BUF_DRV_QUEUED)
			continue;

		/* before sending: the frame may come back at once */
		ctx->state = BUF_HW_QUEUED;
		if (fthd_send_h2t_buffer(dev_priv, ctx))
			fthd_ctx_done(dev_priv, ctx, VB2_BUF_STATE_ERROR);
	}
	return 0;

fail:
	/* vb2: on failure the queued buffers go back to the QUEUED state */
	for (i = 0; i < FTHD_BUFFERS; i++)
		fthd_ctx_done(dev_priv, dev_priv->h2t_bufs + i, VB2_BUF_STATE_QUEUED);
	return ret;
}

static void fthd_stop_streaming(struct vb2_queue *vq)
{
	struct fthd_private *dev_priv = vb2_get_drv_priv(vq);
	struct h2t_buf_ctx *ctx;
	int ret, i;

	ret = dev_priv->powered ? fthd_stop_channel(dev_priv, 0) : -ENODEV;
	dev_priv->streaming = false;

	/* buffers never sent to the firmware will not come back from it */
	for (i = 0; i < FTHD_BUFFERS; i++) {
		ctx = dev_priv->h2t_bufs + i;
		if (ctx->state == BUF_DRV_QUEUED)
			fthd_ctx_done(dev_priv, ctx, VB2_BUF_STATE_ERROR);
	}
	/* the others do, but do not wait for ever if the firmware does not answer */
	if (!ret && !wait_event_timeout(vq->done_wq, !atomic_read(&vq->owned_by_drv_count),
					msecs_to_jiffies(2000)))
		dev_err(&dev_priv->pdev->dev, "the firmware did not return all the buffers\n");
	/* the entries stay valid: buf_cleanup unmaps the buffer from the camera */
	for (i = 0; i < FTHD_BUFFERS; i++)
		fthd_ctx_done(dev_priv, dev_priv->h2t_bufs + i, VB2_BUF_STATE_ERROR);

	/* like macOS: the camera is powered down when nobody streams (runtime PM autosuspend) */
	fthd_stream_put(dev_priv);
}

static struct vb2_ops vb2_queue_ops = {
	.queue_setup            = fthd_buffer_queue_setup,
	.buf_prepare            = fthd_buffer_prepare,
	.buf_cleanup            = fthd_buffer_cleanup,
	.start_streaming        = fthd_start_streaming,
	.stop_streaming         = fthd_stop_streaming,
	.buf_queue              = fthd_buffer_queue,
#if LINUX_VERSION_CODE < KERNEL_VERSION(7, 0, 0)
	.wait_prepare           = vb2_ops_wait_prepare,
	.wait_finish            = vb2_ops_wait_finish,
#endif
};

static struct v4l2_file_operations fthd_vdev_fops = {
	.owner          = THIS_MODULE,
	.open           = v4l2_fh_open,

	.read		= vb2_fop_read,
	.release        = vb2_fop_release,
	.poll           = vb2_fop_poll,
	.mmap           = vb2_fop_mmap,
	.unlocked_ioctl = video_ioctl2
};

static int fthd_v4l2_ioctl_enum_input(struct file *filp, void *priv,
				      struct v4l2_input *input)
{
	if (input->index != 0)
		return -EINVAL;

	memset(input, 0, sizeof(*input));
	strcpy(input->name, "Camera");
	input->type = V4L2_INPUT_TYPE_CAMERA;
	input->std = 0;

	return 0;
}

static int fthd_v4l2_ioctl_g_input(struct file *filp, void *priv, unsigned int *i)
{
	*i = 0;
	return 0;
}

static int fthd_v4l2_ioctl_s_input(struct file *filp, void *priv, unsigned int i)
{
	if (i != 0)
		return -EINVAL;
	return 0;
}

static int fthd_v4l2_ioctl_querycap(struct file *filp, void *priv,
				    struct v4l2_capability *cap)
{
	struct fthd_private *dev_priv = video_drvdata(filp);

	strcpy(cap->driver, "facetimehd");
	strcpy(cap->card, "Apple Facetime HD");
	snprintf(cap->bus_info, sizeof(cap->bus_info), "PCI:%s",
		 pci_name(dev_priv->pdev));

	cap->device_caps = V4L2_CAP_VIDEO_CAPTURE | V4L2_CAP_READWRITE |
			   V4L2_CAP_STREAMING;
	cap->capabilities = cap->device_caps | V4L2_CAP_DEVICE_CAPS;
	return 0;
}

static int fthd_v4l2_ioctl_enum_fmt_vid_cap(struct file *filp, void *priv,
				   struct v4l2_fmtdesc *fmt)
{
	char *desc = NULL;

	switch (fmt->index) {
	case 0:
		fmt->pixelformat = V4L2_PIX_FMT_YUYV;
		desc = "YUYV";
		break;
	case 1:
		fmt->pixelformat = V4L2_PIX_FMT_YVYU;
		desc = "YVYU";
		break;
	/* We don't support the mplane yet
	case 2:
		fmt->pixelformat = V4L2_PIX_FMT_NV16;
		desc = "NV16";
		break;
	*/
	default:
		return -EINVAL;
	}

	fmt->type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
	strscpy(fmt->description, desc, sizeof(fmt->description));

	return 0;
}

static int fthd_v4l2_adjust_format(struct fthd_private *dev_priv,
				   struct v4l2_pix_format *pix)
{

	if (pix->pixelformat != V4L2_PIX_FMT_YUYV &&
	    pix->pixelformat != V4L2_PIX_FMT_YVYU)
		pix->pixelformat = V4L2_PIX_FMT_YUYV;

	if (pix->width < FTHD_MIN_WIDTH)
		pix->width = FTHD_MIN_WIDTH;
	if (pix->width > FTHD_MAX_WIDTH)
		pix->width = FTHD_MAX_WIDTH;
	if (pix->height < FTHD_MIN_HEIGHT)
		pix->height = FTHD_MIN_HEIGHT;
	if (pix->height > FTHD_MAX_HEIGHT)
		pix->height = FTHD_MAX_HEIGHT;

	/*
	 * What macOS declares for the same ISP output (CVImageBuffer
	 * attachments of every frame): BT.709 primaries, transfer function and
	 * YCbCr matrix, video range. With V4L2_COLORSPACE_SRGB applications
	 * decoded the frames with the BT.601 matrix.
	 */
	pix->colorspace = V4L2_COLORSPACE_REC709;
	pix->ycbcr_enc = V4L2_YCBCR_ENC_709;
	pix->quantization = V4L2_QUANTIZATION_LIM_RANGE;
	pix->xfer_func = V4L2_XFER_FUNC_709;
	pix->field = V4L2_FIELD_NONE;
	pix->width = ALIGN(pix->width, 8);

	switch (pix->pixelformat) {
/*
	case V4L2_PIX_FMT_NV16:
		pix->sizeimage = pix->width * pix->height;
		pix->bytesperline = pix->width;
		break;
*/
	case V4L2_PIX_FMT_YUYV:
	case V4L2_PIX_FMT_YVYU:
	default:
		pix->bytesperline = pix->width * 2;
		pix->sizeimage = pix->bytesperline * pix->height;
		break;
	}

	return 0;
}

static int fthd_v4l2_ioctl_try_fmt_vid_cap(struct file *filp, void *_priv,
					   struct v4l2_format *fmt)
{
	struct fthd_private *dev_priv = video_drvdata(filp);

	pr_debug("%s: %dx%d\n", __FUNCTION__, fmt->fmt.pix.width, fmt->fmt.pix.height);

	if (fmt->type != V4L2_BUF_TYPE_VIDEO_CAPTURE)
		return -EINVAL;

	return fthd_v4l2_adjust_format(dev_priv, &fmt->fmt.pix);
}

static int fthd_v4l2_ioctl_g_fmt_vid_cap(struct file *filp, void *priv,
					 struct v4l2_format *fmt)
{
	struct fthd_private *dev_priv = video_drvdata(filp);

	pr_debug("%s\n", __FUNCTION__);
	fmt->type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
	fmt->fmt.pix = dev_priv->fmt.fmt;

	return 0;
}

static int fthd_v4l2_ioctl_s_fmt_vid_cap(struct file *filp, void *priv,
					 struct v4l2_format *fmt)
{
	struct fthd_private *dev_priv = video_drvdata(filp);
	int ret;

	if (fmt->type != V4L2_BUF_TYPE_VIDEO_CAPTURE)
		return -EINVAL;

	/* the buffers were allocated for the current format */
	if (vb2_is_busy(&dev_priv->vb2_queue))
		return -EBUSY;

	ret = fthd_v4l2_adjust_format(dev_priv, &fmt->fmt.pix);
	if (ret)
		return ret;

	pr_debug("%c%c%c%c\n", fmt->fmt.pix.pixelformat, fmt->fmt.pix.pixelformat >> 8,
		 fmt->fmt.pix.pixelformat >> 16, fmt->fmt.pix.pixelformat >> 24);

	dev_priv->fmt.fmt = fmt->fmt.pix;

	switch (fmt->fmt.pix.pixelformat) {
	case V4L2_PIX_FMT_NV16:
		dev_priv->fmt.planes = 2;
		break;
	case V4L2_PIX_FMT_YUYV:
	case V4L2_PIX_FMT_YVYU:
		dev_priv->fmt.planes = 1;
		break;
	}

	return 0;
}


static int fthd_v4l2_ioctl_g_parm(struct file *filp, void *priv,
		struct v4l2_streamparm *parm)
{
        struct fthd_private *priv_dev = video_drvdata(filp);
	struct v4l2_fract timeperframe = {
		.numerator = priv_dev->frametime,
		.denominator = 1000,
	};

	if (parm->type != V4L2_BUF_TYPE_VIDEO_CAPTURE)
		return -EINVAL;

	parm->parm.capture.readbuffers = FTHD_BUFFERS;
	parm->parm.capture.capability = V4L2_CAP_TIMEPERFRAME;
	parm->parm.capture.timeperframe = timeperframe;
	return 0;
}

static int fthd_v4l2_ioctl_s_parm(struct file *filp, void *priv,
		struct v4l2_streamparm *parm)
{

        struct fthd_private *dev_priv = video_drvdata(filp);
	struct v4l2_fract *timeperframe;

	if (parm->type != V4L2_BUF_TYPE_VIDEO_CAPTURE)
		return -EINVAL;

	timeperframe = &parm->parm.capture.timeperframe;

	if(timeperframe->denominator == 0) {
		timeperframe->numerator = 20;
		timeperframe->denominator = 1000;
	}

	dev_priv->frametime = clamp_t(unsigned int, timeperframe->numerator * 1000 /
				timeperframe->denominator, 20, 500);

	return fthd_v4l2_ioctl_g_parm(filp, priv, parm);
}

static int fthd_v4l2_ioctl_enum_framesizes(struct file *filp, void *priv,
		struct v4l2_frmsizeenum *sizes)
{
	if (sizes->index)
		return -EINVAL;

	if (sizes->pixel_format != V4L2_PIX_FMT_YUYV &&
	    sizes->pixel_format != V4L2_PIX_FMT_YVYU)
		return -EINVAL;

	sizes->type = V4L2_FRMSIZE_TYPE_DISCRETE;
	sizes->discrete.width = FTHD_MAX_WIDTH;
	sizes->discrete.height = FTHD_MAX_HEIGHT;

	return 0;
}

static int fthd_v4l2_ioctl_enum_frameintervals(struct file *filp, void *priv,
		struct v4l2_frmivalenum *interval)
{
	pr_debug("%s\n", __FUNCTION__);

	if (interval->index)
		return -EINVAL;

	if (interval->pixel_format != V4L2_PIX_FMT_YUYV &&
	    interval->pixel_format != V4L2_PIX_FMT_YVYU &&
	    interval->pixel_format != V4L2_PIX_FMT_NV16)
		return -EINVAL;

	if (interval->width & 7
	    || interval->width > FTHD_MAX_WIDTH
	    || interval->height > FTHD_MAX_HEIGHT)
		return -EINVAL;

	interval->type = V4L2_FRMIVAL_TYPE_DISCRETE;
	interval->discrete.numerator = 1;
	interval->discrete.denominator = 30;

	return 0;
}

static int fthd_v4l2_ioctl_subscribe_event(struct v4l2_fh *fh,
		const struct v4l2_event_subscription *sub)
{
	switch (sub->type) {
	case V4L2_EVENT_CTRL:
		return v4l2_ctrl_subscribe_event(fh, sub);
	}

	return -EINVAL;
}

static struct v4l2_ioctl_ops fthd_ioctl_ops = {
	.vidioc_enum_input      = fthd_v4l2_ioctl_enum_input,
	.vidioc_g_input         = fthd_v4l2_ioctl_g_input,
	.vidioc_s_input         = fthd_v4l2_ioctl_s_input,
	.vidioc_enum_fmt_vid_cap = fthd_v4l2_ioctl_enum_fmt_vid_cap,
	.vidioc_try_fmt_vid_cap = fthd_v4l2_ioctl_try_fmt_vid_cap,

	.vidioc_g_fmt_vid_cap   = fthd_v4l2_ioctl_g_fmt_vid_cap,
	.vidioc_s_fmt_vid_cap   = fthd_v4l2_ioctl_s_fmt_vid_cap,
	.vidioc_querycap        = fthd_v4l2_ioctl_querycap,


        .vidioc_reqbufs         = vb2_ioctl_reqbufs,
	.vidioc_create_bufs     = vb2_ioctl_create_bufs,
	.vidioc_querybuf        = vb2_ioctl_querybuf,
	.vidioc_qbuf            = vb2_ioctl_qbuf,
	.vidioc_dqbuf           = vb2_ioctl_dqbuf,
	.vidioc_expbuf          = vb2_ioctl_expbuf,
	.vidioc_streamon        = vb2_ioctl_streamon,
	.vidioc_streamoff       = vb2_ioctl_streamoff,

	.vidioc_g_parm          = fthd_v4l2_ioctl_g_parm,
	.vidioc_s_parm          = fthd_v4l2_ioctl_s_parm,
	.vidioc_enum_framesizes = fthd_v4l2_ioctl_enum_framesizes,
	.vidioc_enum_frameintervals = fthd_v4l2_ioctl_enum_frameintervals,

	.vidioc_subscribe_event	= fthd_v4l2_ioctl_subscribe_event,
	.vidioc_unsubscribe_event = v4l2_event_unsubscribe,
};

static int fthd_g_volatile_ctrl(struct v4l2_ctrl *ctrl)
{
	pr_debug("id = %x\n", ctrl->id);
	return -EINVAL;
}

static int fthd_s_ctrl(struct v4l2_ctrl *ctrl)
{
	struct fthd_private *dev_priv = container_of(ctrl->handler, struct fthd_private, v4l2_ctrl_handler);
	int ret = -EINVAL;

	pr_debug("id = %x, val = %d\n", ctrl->id, ctrl->val);
	if (ctrl->id == V4L2_CID_EXPOSURE_AUTO_PRIORITY)
		dev_priv->ae_priority = ctrl->val;
	/* not streaming (camera possibly off): the value is kept and applied at stream start */
	if (!dev_priv->streaming)
		return 0;

	switch(ctrl->id) {
	case V4L2_CID_CONTRAST:
		ret = fthd_isp_cmd_channel_contrast_set(dev_priv, 0, ctrl->val);
		break;
	case V4L2_CID_BRIGHTNESS:
		ret = fthd_isp_cmd_channel_brightness_set(dev_priv, 0, ctrl->val);
		break;
	case V4L2_CID_SATURATION:
		ret = fthd_isp_cmd_channel_saturation_set(dev_priv, 0, ctrl->val);
		break;
	case V4L2_CID_HUE:
		ret = fthd_isp_cmd_channel_hue_set(dev_priv, 0, ctrl->val);
		break;
	case V4L2_CID_AUTO_WHITE_BALANCE:
		ret = fthd_isp_cmd_channel_awb(dev_priv, 0, ctrl->val);
		break;
	case V4L2_CID_EXPOSURE_AUTO_PRIORITY:
		ret = fthd_isp_ae_frame_rates_set(dev_priv);
		break;
	default:
		break;

	}
	pr_debug("ret = %d\n", ret);
	return ret;
}

static const struct v4l2_ctrl_ops fthd_ctrl_ops = {
	.g_volatile_ctrl = fthd_g_volatile_ctrl,
	.s_ctrl = fthd_s_ctrl,
};

/* Last reference gone: driver unbound and every file descriptor closed. */
static void fthd_v4l2_release(struct v4l2_device *v4l2_dev)
{
	struct fthd_private *dev_priv = container_of(v4l2_dev, struct fthd_private, v4l2_dev);

	v4l2_ctrl_handler_free(&dev_priv->v4l2_ctrl_handler);
	kfree(dev_priv);
}

int fthd_v4l2_register(struct fthd_private *dev_priv)
{
	struct v4l2_device *v4l2_dev = &dev_priv->v4l2_dev;
	struct video_device *vdev;
	struct vb2_queue *q;
	int ret;

	ret = v4l2_device_register(&dev_priv->pdev->dev, v4l2_dev);
	if (ret) {
		pr_err("v4l2_device_register: %d\n", ret);
		return ret;
	}

	vdev = video_device_alloc();
	if (!vdev) {
		ret = -ENOMEM;
		goto fail;
	}
	dev_priv->videodev = vdev;

	q = &dev_priv->vb2_queue;
	q->type = V4L2_BUF_TYPE_VIDEO_CAPTURE;
	q->io_modes = VB2_MMAP | VB2_USERPTR | VB2_DMABUF | VB2_READ;
	q->drv_priv = dev_priv;
	q->ops = &vb2_queue_ops;
	q->mem_ops = &vb2_dma_sg_memops;
	q->buf_struct_size = 0;//sizeof(struct vpif_cap_buffer);
	q->timestamp_flags = V4L2_BUF_FLAG_TIMESTAMP_MONOTONIC;
#if LINUX_VERSION_CODE < KERNEL_VERSION(6,8,0)
	q->min_buffers_needed = 1;
#else
	q->min_queued_buffers = 1;
#endif
	q->lock = &dev_priv->vb2_queue_lock;

	ret = vb2_queue_init(q);
	if (ret) {
		video_device_release(vdev);
		goto fail;
	}

	v4l2_ctrl_handler_init(&dev_priv->v4l2_ctrl_handler, 4);
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_BRIGHTNESS, 0, 0xff, 1, 0x80);
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_CONTRAST, 0, 0xff, 1, 0x80);
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_SATURATION, 0, 0xff, 1, 0x80);
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_HUE, 0, 0xff, 1, 0x80);
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_AUTO_WHITE_BALANCE, 0, 1, 1, 1);
	/* on, as macOS: longer exposure (down to 12 fps) before more gain */
	v4l2_ctrl_new_std(&dev_priv->v4l2_ctrl_handler, &fthd_ctrl_ops,
			  V4L2_CID_EXPOSURE_AUTO_PRIORITY, 0, 1, 1, 1);

	if (dev_priv->v4l2_ctrl_handler.error) {
		pr_err("failed to setup control handlers\n");
		ret = dev_priv->v4l2_ctrl_handler.error;
		goto fail_ctrl;
	}
#if LINUX_VERSION_CODE < KERNEL_VERSION(4,8,0)
	dev_priv->alloc_ctx = vb2_dma_sg_init_ctx(&dev_priv->pdev->dev);
#endif
	vdev->v4l2_dev = v4l2_dev;
	strcpy(vdev->name, "Apple Facetime HD"); // XXX: Length?
	vdev->vfl_dir = VFL_DIR_RX;
	vdev->fops = &fthd_vdev_fops;
	vdev->ioctl_ops = &fthd_ioctl_ops;
	vdev->queue = q;
	/* the same lock as the queue: S_FMT must not race with REQBUFS */
	vdev->lock = &dev_priv->vb2_queue_lock;
	vdev->release = video_device_release;
	vdev->ctrl_handler = &dev_priv->v4l2_ctrl_handler;
#if LINUX_VERSION_CODE >= KERNEL_VERSION(5,4,0)
	vdev->device_caps = V4L2_CAP_VIDEO_CAPTURE | V4L2_CAP_READWRITE |
			    V4L2_CAP_STREAMING;
#endif
	video_set_drvdata(vdev, dev_priv);

	/* complete before the device appears: udev and PipeWire open it at once */
	dev_priv->fmt.fmt.pixelformat = V4L2_PIX_FMT_YUYV;
	dev_priv->fmt.fmt.width = 1280;
	dev_priv->fmt.fmt.height = 720;
	dev_priv->fmt.planes = 1;
	fthd_v4l2_adjust_format(dev_priv, &dev_priv->fmt.fmt);

	ret = video_register_device(vdev, VFL_TYPE_VIDEO, -1);
	if (ret)
		goto fail_ctrl;

	/* from here on dev_priv lives until the last file descriptor is closed */
	v4l2_dev->release = fthd_v4l2_release;
	return 0;

fail_ctrl:
	v4l2_ctrl_handler_free(&dev_priv->v4l2_ctrl_handler);
	video_device_release(vdev);
fail:
	v4l2_device_unregister(&dev_priv->v4l2_dev);
	return ret;
}

/*
 * The stream, if any, is stopped and its buffers freed here. An application may still hold the
 * device open: the caller drops its reference with v4l2_device_put() when it has finished with
 * dev_priv.
 */
void fthd_v4l2_unregister(struct fthd_private *dev_priv)
{
	vb2_video_unregister_device(dev_priv->videodev);
	v4l2_device_unregister(&dev_priv->v4l2_dev);
}
