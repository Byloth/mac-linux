/*
 * SPDX-License-Identifier: GPL-2.0-only
 *
 * FacetimeHD camera driver
 *
 * Copyright (C) 2015 Sven Schnelle <svens@stackframe.org>
 *
 */

#include <linux/delay.h>
#include <linux/dma-mapping.h>
#include <linux/printk.h>
#include "fthd_drv.h"
#include "fthd_isp.h"
#include "fthd_hw.h"
#include "fthd_buffer.h"

#define GET_IOMMU_PAGES(_x) (((_x) + 4095)/4096)

struct buf_ctx {
	struct fthd_plane plane[4];
	struct isp_mem_obj *isphdr;
};

static int iommu_allocator_init(struct fthd_private *dev_priv)
{
        dev_priv->iommu = kzalloc(sizeof(struct resource), GFP_KERNEL);
	if (!dev_priv->iommu)
	    return -ENOMEM;

	dev_priv->iommu->start = 0;
	dev_priv->iommu->end = 4095;
	return 0;
}

struct iommu_obj *iommu_allocate_sgtable(struct fthd_private *dev_priv, struct sg_table *sgtable)
{
	struct iommu_obj *obj;
	struct resource *root = dev_priv->iommu;
	struct scatterlist *sg;
	dma_addr_t start, end;
	int ret, i;
	int pages = 0;

	/*
	 * Large tables are chained: walk them with for_each_sg(), never by indexing sgl.
	 * The camera IOMMU maps whole pages, so only the start of the first segment and the end
	 * of the last one may be unaligned (USERPTR); the start is kept in byte_offset.
	 */
	for_each_sg(sgtable->sgl, sg, sgtable->nents, i) {
		start = sg_dma_address(sg);
		end = start + sg_dma_len(sg);
		if ((i > 0 && !IS_ALIGNED(start, 4096)) ||
		    (i < sgtable->nents - 1 && !IS_ALIGNED(end, 4096))) {
			dev_dbg(&dev_priv->pdev->dev, "buffer segment %d not page aligned, refused\n", i);
			return NULL;
		}
		pages += GET_IOMMU_PAGES(end) - (start >> 12);
	}

	if (!pages)
		return NULL;

	obj = kzalloc(sizeof(struct iommu_obj), GFP_KERNEL);
	if (!obj)
		return NULL;

	obj->base.name = "S2 IOMMU";
	ret = allocate_resource(root, &obj->base, pages, root->start, root->end,
				1, NULL, NULL);
	if (ret) {
		dev_dbg(&dev_priv->pdev->dev,
			"Failed to allocate resource (size: %d, start: %Ld, end: %Ld)\n",
			pages, root->start, root->end);
		kfree(obj);
		return NULL;
	}

	obj->offset = obj->base.start - root->start;
	obj->size = pages;
	obj->byte_offset = offset_in_page(sg_dma_address(sgtable->sgl));

	/* the IOMMU lives in the camera: programmed now if powered, otherwise at power-up */
	if (dev_priv->powered)
		fthd_iommu_program(dev_priv, obj, sgtable);

	pr_debug("allocated %d pages @ %p / offset %d\n", obj->size, obj, obj->offset);
	return obj;
}

void fthd_iommu_program(struct fthd_private *dev_priv, struct iommu_obj *obj, struct sg_table *sgtable)
{
	struct scatterlist *sg;
	dma_addr_t page, last;
	int i, slot = obj->offset;

	for_each_sg(sgtable->sgl, sg, sgtable->nents, i) {
		last = GET_IOMMU_PAGES(sg_dma_address(sg) + sg_dma_len(sg));
		for (page = sg_dma_address(sg) >> 12; page < last; page++, slot++) {
			if (WARN_ON_ONCE(slot >= obj->offset + obj->size))
				return;
			FTHD_S2_REG_WRITE(page, 0x9000 + slot * 4);
		}
	}
}

void iommu_free(struct fthd_private *dev_priv, struct iommu_obj *obj)
{
	int i;
	pr_debug("freeing %p\n", obj);

	if (!obj)
		return;
	
	if (dev_priv->powered)
		for (i = obj->offset; i < obj->offset + obj->size; i++)
			FTHD_S2_REG_WRITE(0, 0x9000 + i * 4);

	release_resource(&obj->base);
	kfree(obj);
	obj = NULL;
}

static void iommu_allocator_destroy(struct fthd_private *dev_priv)
{
	kfree(dev_priv->iommu);
}

/* empty IOMMU table: called at every power-up, before the buffers are reprogrammed */
void fthd_iommu_clear(struct fthd_private *dev_priv)
{
	int i;
	for(i = 0; i < 0x1000; i++)
		FTHD_S2_REG_WRITE(0, 0x9000 + i * 4);
}

int fthd_buffer_init(struct fthd_private *dev_priv)
{
	return iommu_allocator_init(dev_priv);
}

void fthd_buffer_exit(struct fthd_private *dev_priv)
{
	iommu_allocator_destroy(dev_priv);
}
