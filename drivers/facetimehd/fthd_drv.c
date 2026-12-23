/*
 * SPDX-License-Identifier: GPL-2.0-only
 *
 * FacetimeHD camera driver
 *
 * Copyright (C) 2014 Patrik Jakobsson (patrik.r.jakobsson@gmail.com)
 *
 */

#include <linux/delay.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/pci.h>
#include <linux/version.h>
#if LINUX_VERSION_CODE < KERNEL_VERSION(5,4,0)
#include <linux/pci-aspm.h>
#endif
#include <linux/io.h>
#include <linux/interrupt.h>
#include <linux/workqueue.h>
#include <linux/spinlock.h>
#include <linux/sched.h>
#include <linux/wait.h>
#include <linux/videodev2.h>
#include <linux/pm_runtime.h>
#include <linux/pm_domain.h>
#include "fthd_drv.h"
#include "fthd_hw.h"
#include "fthd_isp.h"
#include "fthd_ringbuf.h"
#include "fthd_buffer.h"
#include "fthd_v4l2.h"
#include "fthd_debugfs.h"

static void fthd_pci_unmap(struct fthd_private *dev_priv)
{
	if (dev_priv->s2_io)
		iounmap(dev_priv->s2_io);
	if (dev_priv->s2_mem)
		iounmap(dev_priv->s2_mem);
	if (dev_priv->isp_io)
		iounmap(dev_priv->isp_io);
	dev_priv->s2_io = dev_priv->s2_mem = dev_priv->isp_io = NULL;
}

static int fthd_pci_reserve_mem(struct fthd_private *dev_priv)
{
	unsigned long start;
	unsigned long len;
	int ret;

	/* Reserve resources */
	ret = pci_request_region(dev_priv->pdev, FTHD_PCI_S2_IO, "S2 IO");
	if (ret) {
		dev_err(&dev_priv->pdev->dev, "Failed to request S2 IO\n");
		return ret;
	}

	ret = pci_request_region(dev_priv->pdev, FTHD_PCI_ISP_IO, "ISP IO");
	if (ret) {
		dev_err(&dev_priv->pdev->dev, "Failed to request ISP IO\n");
		pci_release_region(dev_priv->pdev, FTHD_PCI_S2_IO);
		return ret;
	}

	ret = pci_request_region(dev_priv->pdev, FTHD_PCI_S2_MEM, "S2 MEM");
	if (ret) {
		pci_release_region(dev_priv->pdev, FTHD_PCI_ISP_IO);
		pci_release_region(dev_priv->pdev, FTHD_PCI_S2_IO);
		return ret;
	}

	/* S2 IO */
	start = pci_resource_start(dev_priv->pdev, FTHD_PCI_S2_IO);
	len = pci_resource_len(dev_priv->pdev, FTHD_PCI_S2_IO);
	dev_priv->s2_io = ioremap(start, len);
	dev_priv->s2_io_len = len;

	/* S2 MEM */
	start = pci_resource_start(dev_priv->pdev, FTHD_PCI_S2_MEM);
	len = pci_resource_len(dev_priv->pdev, FTHD_PCI_S2_MEM);
	dev_priv->s2_mem = ioremap(start, len);
	dev_priv->s2_mem_len = len;

	/* ISP IO */
	start = pci_resource_start(dev_priv->pdev, FTHD_PCI_ISP_IO);
	len = pci_resource_len(dev_priv->pdev, FTHD_PCI_ISP_IO);
	dev_priv->isp_io = ioremap(start, len);
	dev_priv->isp_io_len = len;

	if (!dev_priv->s2_io || !dev_priv->s2_mem || !dev_priv->isp_io) {
		fthd_pci_unmap(dev_priv);
		pci_release_region(dev_priv->pdev, FTHD_PCI_S2_MEM);
		pci_release_region(dev_priv->pdev, FTHD_PCI_ISP_IO);
		pci_release_region(dev_priv->pdev, FTHD_PCI_S2_IO);
		return -ENOMEM;
	}

	pr_debug("Allocated S2 regs (BAR %d). %u bytes at 0x%p\n",
		 FTHD_PCI_S2_IO, dev_priv->s2_io_len, dev_priv->s2_io);

	pr_debug("Allocated S2 mem (BAR %d). %u bytes at 0x%p\n",
		 FTHD_PCI_S2_MEM, dev_priv->s2_mem_len, dev_priv->s2_mem);

	pr_debug("Allocated ISP regs (BAR %d). %u bytes at 0x%p\n",
		 FTHD_PCI_ISP_IO, dev_priv->isp_io_len, dev_priv->isp_io);

	return 0;
}

static void sharedmalloc_handler(struct fthd_private *dev_priv,
				 struct fw_channel *chan,
				 u32 entry)
{
	u32 request_size, response_size, address;
	struct isp_mem_obj *obj, *tmp;
	int ret;

	request_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_REQUEST_SIZE);
	response_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_RESPONSE_SIZE);
	address = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_ADDRESS_FLAGS) & ~ 3;

	if (address) {
		pr_debug("Firmware wants to free memory at %08x\n", address);
		/* only what this handler allocated: the address comes from the camera */
		list_for_each_entry_safe(obj, tmp, &dev_priv->shared_objs, node) {
			if (obj->offset + 64 != address)
				continue;
			list_del(&obj->node);
			isp_mem_destroy(obj);
			break;
		}

		ret = fthd_channel_ringbuf_send(dev_priv, chan, 0, 0, 0, NULL);
		if (ret)
			pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);
	} else {
		if (!request_size || request_size > dev_priv->s2_mem_len)
			return;
		obj = isp_mem_create(dev_priv, FTHD_MEM_SHAREDMALLOC, request_size + 64);
		if (!obj)
			return;

		pr_debug("Firmware allocated %d bytes at %08lx (tag %c%c%c%c)\n", request_size, obj->offset,
			 response_size >> 24,response_size >> 16,
			 response_size >> 8, response_size);
		list_add(&obj->node, &dev_priv->shared_objs);
		ret = fthd_channel_ringbuf_send(dev_priv, chan, obj->offset + 64, 0, 0, NULL);
		if (ret)
			pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);

	}

}


static void terminal_handler(struct fthd_private *dev_priv,
				 struct fw_channel *chan,
				 u32 entry)
{
	u32 request_size, response_size, address;
	char buf[512];
	static DEFINE_RATELIMIT_STATE(rs, 5 * HZ, 200);

	request_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_REQUEST_SIZE);
	response_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_RESPONSE_SIZE);
	address = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_ADDRESS_FLAGS) & ~ 3;

	if (!address || !request_size)
		return;

	if (request_size > 512)
		request_size = 512;
	/* a start is about 100 lines; a camera in trouble writes thousands */
	if (!__ratelimit(&rs))
		return;
	FTHD_S2_MEMCPY_FROMIO(buf, address, request_size);
	pr_info("FWMSG: %.*s", request_size, buf);
}

static void buf_t2h_handler(struct fthd_private *dev_priv,
			    struct fw_channel *chan,
			    u32 entry)
{
	u32 request_size, response_size, address;
	int ret;
	request_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_REQUEST_SIZE);
	response_size = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_RESPONSE_SIZE);
	address = FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_ADDRESS_FLAGS);

	if (address & 1)
		return;


	fthd_buffer_return_handler(dev_priv, address & ~3, request_size);
	ret = fthd_channel_ringbuf_send(dev_priv, chan, (response_size & 0x10000000) ? address : 0,
					0, 0x80000000, NULL);
	if (ret)
		pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);

}

static void io_t2h_handler(struct fthd_private *dev_priv,
				 struct fw_channel *chan,
				 u32 entry)
{
	int ret = fthd_channel_ringbuf_send(dev_priv, chan, 0, 0, 0, NULL);
	if (ret)
		pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);

}

static void fthd_handle_irq(struct fthd_private *dev_priv, struct fw_channel *chan)
{
	u32 entry;
	int ret;

	if (chan == dev_priv->channel_io) {
		pr_debug("IO channel ready\n");
		wake_up(&chan->wq);
		return;
	}

	if (chan == dev_priv->channel_buf_h2t) {
		pr_debug("H2T channel ready\n");
		wake_up(&chan->wq);
		return;
	}

	if (chan == dev_priv->channel_debug) {
		pr_debug("DEBUG channel ready\n");
		wake_up(&chan->wq);
		return;
	}

	while((entry = fthd_channel_ringbuf_receive(dev_priv, chan)) != (u32)-1) {
		pr_debug("channel %s: message available, address %08x\n", chan->name, FTHD_S2_MEM_READ(entry + FTHD_RINGBUF_ADDRESS_FLAGS));
		if (chan == dev_priv->channel_shared_malloc) {
			sharedmalloc_handler(dev_priv, chan, entry);
		} else if (chan == dev_priv->channel_terminal) {
			terminal_handler(dev_priv, chan, entry);
			ret = fthd_channel_ringbuf_send(dev_priv, chan, 0, 0, 0, NULL);
			if (ret)
				pr_err("%s: fthd_channel_ringbuf_send: %d\n", __FUNCTION__, ret);
		} else if (chan == dev_priv->channel_buf_t2h) {
			buf_t2h_handler(dev_priv, chan, entry);
		} else if (chan == dev_priv->channel_io_t2h) {
			io_t2h_handler(dev_priv, chan, entry);
		}
	}
}

static void fthd_irq_uninstall(struct fthd_private *dev_priv)
{
	free_irq(dev_priv->pdev->irq, dev_priv);
}

static void fthd_irq_work(struct work_struct *work)
{
	struct fthd_private *dev_priv = container_of(work, struct fthd_private, irq_work);
	struct fw_channel *chan;

	u32 pending;
	int i, tries;

	if (!READ_ONCE(dev_priv->powered))
		return;

	for (tries = 0; tries < 500; tries++) {
		spin_lock_irq(&dev_priv->io_lock);
		pending = FTHD_ISP_REG_READ(ISP_IRQ_STATUS);
		spin_unlock_irq(&dev_priv->io_lock);

		/* all ones: the camera is gone from the bus */
		if (pending == 0xffffffff || !(pending & 0xf0))
			break;

		pci_write_config_dword(dev_priv->pdev, 0x94, 0);
		spin_lock_irq(&dev_priv->io_lock);
		FTHD_ISP_REG_WRITE(pending, ISP_IRQ_CLEAR);
		spin_unlock_irq(&dev_priv->io_lock);
		pci_write_config_dword(dev_priv->pdev, 0x90, 0x200);

		for(i = 0; i < dev_priv->num_channels; i++) {
			chan = dev_priv->channels[i];
			if (!((0x10 << chan->source) & pending))
				continue;
			fthd_handle_irq(dev_priv, chan);
		}
	}

	if (tries >= 500) {
		/* the handler stays installed (fthd_pci_remove frees it): the source is masked */
		dev_err(&dev_priv->pdev->dev, "irq stuck, disabling\n");
		fthd_irq_disable(dev_priv);
	}
	pci_write_config_dword(dev_priv->pdev, 0x94, 0x200);
}

static irqreturn_t fthd_irq_handler(int irq, void *arg)
{
	struct fthd_private *dev_priv = arg;
	u32 pending;
	unsigned long flags;

	dev_priv->irq_calls++;
	/* camera off: registers read as all ones, nothing can be pending */
	if (!READ_ONCE(dev_priv->powered))
		return IRQ_NONE;

	spin_lock_irqsave(&dev_priv->io_lock, flags);
	pending = FTHD_ISP_REG_READ(ISP_IRQ_STATUS);
	spin_unlock_irqrestore(&dev_priv->io_lock, flags);

	if (pending == 0xffffffff || !(pending & 0xf0))
		return IRQ_NONE;

	schedule_work(&dev_priv->irq_work);

	return IRQ_HANDLED;
}

static int fthd_irq_install(struct fthd_private *dev_priv)
{
	int ret;

	ret = request_irq(dev_priv->pdev->irq, fthd_irq_handler, IRQF_SHARED,
			  KBUILD_MODNAME, (void *)dev_priv);

	if (ret)
		dev_err(&dev_priv->pdev->dev, "Failed to request IRQ\n");

	return ret;
}

static int fthd_pci_set_dma_mask(struct fthd_private *dev_priv,
				 unsigned int mask)
{
	int ret;

	ret = dma_set_mask_and_coherent(&dev_priv->pdev->dev, DMA_BIT_MASK(mask));
	if (ret) {
		dev_err(&dev_priv->pdev->dev, "Failed to set %u pci dma mask\n",
			mask);
		return ret;
	}

	dev_priv->dma_mask = mask;

	return 0;
}

static void fthd_stop_firmware(struct fthd_private *dev_priv)
{
	fthd_isp_cmd_stop(dev_priv);
	isp_powerdown(dev_priv);
}

/* Rewrite the memory BARs from the resources the PCI core assigned at enumeration. */
static void fthd_rewrite_bars(struct pci_dev *pdev)
{
	int i;

	for (i = 0; i < PCI_STD_NUM_BARS; i++) {
		struct resource *res = &pdev->resource[i];
		int reg = PCI_BASE_ADDRESS_0 + i * 4;

		if (!(res->flags & IORESOURCE_MEM) || !res->start)
			continue;
		pci_write_config_dword(pdev, reg, lower_32_bits(res->start));
		if (res->flags & IORESOURCE_MEM_64) {
			pci_write_config_dword(pdev, reg + 4, upper_32_bits(res->start));
			i++;
		}
	}
}

static unsigned int poweroff_delay_ms = 3000;
module_param(poweroff_delay_ms, uint, 0444);
MODULE_PARM_DESC(poweroff_delay_ms, "Initial runtime PM autosuspend delay: the camera is powered down this long after the last stream stops (default 3000; later: power/autosuspend_delay_ms in sysfs)");

/*
 * Camera power. ACPI \_SB.PCI0.RP04.CMRA.CMPE(1): power on (GPIO 42), root port RP04 in D0,
 * link enabled, wait up to 1 s for the link. CMPE(0): camera and RP04 in D3, link disabled,
 * power cut, configuration space lost.
 *
 * The camera is powered only while used (like macOS), through runtime PM: an application
 * streaming holds a runtime PM reference; autosuspend powers the camera down
 * poweroff_delay_ms after the last stream stops. The power switch is separate from the
 * device, so it is wrapped around the PCI bus callbacks with a PM domain, like
 * vga_switcheroo_init_domain_pm_ops() does for the discrete GPUs: the PCI core saves and
 * restores the configuration (BARs, MSI) and knows the real state of the device. A camera
 * that is off during system suspend is left alone (direct-complete): it stays unpowered
 * while the machine sleeps, and nothing touches it at resume.
 */

/* Probe only: power on and, if the power was cut before (previous driver instance), rewrite the BARs. */
static void fthd_cmpe_on(struct fthd_private *dev_priv)
{
	struct pci_dev *pdev = dev_priv->pdev;
	u32 bar0 = 0;

	fthd_acpi_cmpe(pdev, 1);
	pci_set_power_state(pdev, PCI_D0);
	pci_read_config_dword(pdev, PCI_BASE_ADDRESS_0, &bar0);
	if ((bar0 & PCI_BASE_ADDRESS_MEM_MASK) !=
	    ((u32)pci_resource_start(pdev, 0) & PCI_BASE_ADDRESS_MEM_MASK)) {
		dev_info(&pdev->dev, "configuration lost while powered down, rewriting the BARs\n");
		fthd_rewrite_bars(pdev);
	}
}

static int fthd_domain_runtime_suspend(struct device *dev)
{
	/* driver callback (firmware down), then the PCI core saves the state and goes to D3hot */
	int ret = dev->bus->pm->runtime_suspend(dev);

	if (ret)
		return ret;
	fthd_acpi_cmpe(to_pci_dev(dev), 0);
	dev_dbg(dev, "camera powered down\n");
	return 0;
}

static int fthd_domain_runtime_resume(struct device *dev)
{
	fthd_acpi_cmpe(to_pci_dev(dev), 1);
	dev_dbg(dev, "camera powered up\n");
	/* the PCI core brings it to D0 and restores the state, then the driver callback */
	return dev->bus->pm->runtime_resume(dev);
}

/* What the interrupt path looks like when the firmware does not answer (debug aid). */
static void fthd_dump_irq_state(struct fthd_private *dev_priv)
{
	struct pci_dev *pdev = dev_priv->pdev;
	u16 ctrl = 0, cmd = 0;
	u32 lo = 0, hi = 0, r90 = 0, r94 = 0;
	u16 data = 0;
	int pos = pdev->msi_cap;

	pci_read_config_word(pdev, PCI_COMMAND, &cmd);
	if (pos) {
		pci_read_config_word(pdev, pos + PCI_MSI_FLAGS, &ctrl);
		pci_read_config_dword(pdev, pos + PCI_MSI_ADDRESS_LO, &lo);
		if (ctrl & PCI_MSI_FLAGS_64BIT) {
			pci_read_config_dword(pdev, pos + PCI_MSI_ADDRESS_HI, &hi);
			pci_read_config_word(pdev, pos + PCI_MSI_DATA_64, &data);
		} else {
			pci_read_config_word(pdev, pos + PCI_MSI_DATA_32, &data);
		}
	}
	pci_read_config_dword(pdev, 0x90, &r90);
	pci_read_config_dword(pdev, 0x94, &r94);
	dev_info(&pdev->dev,
		 "irq state: cmd %04x msi ctrl %04x addr %08x%08x data %04x cfg90 %08x cfg94 %08x isp status %08x enable %08x irqs %u\n",
		 cmd, ctrl, hi, lo, data, r90, r94, FTHD_ISP_REG_READ(ISP_IRQ_STATUS),
		 FTHD_ISP_REG_READ(ISP_IRQ_ENABLE), dev_priv->irq_calls);
}

/* Firmware down, camera memory freed. Called with power_lock held. */
static void fthd_fw_stop(struct fthd_private *dev_priv)
{
	if (!dev_priv->powered)
		return;

	fthd_stop_firmware(dev_priv);
	/* no more interrupts: the channels are about to be freed */
	fthd_irq_disable(dev_priv);
	WRITE_ONCE(dev_priv->powered, false);
	synchronize_irq(dev_priv->pdev->irq);
	cancel_work_sync(&dev_priv->irq_work);

	isp_uninit(dev_priv);
	fthd_hw_deinit(dev_priv);
	fthd_buffers_forget(dev_priv);
	dev_info(&dev_priv->pdev->dev, "firmware stopped\n");
}

static int fthd_firmware_start(struct fthd_private *dev_priv);

/* Hardware init, firmware, set file, buffers. Called with power_lock held, camera powered. */
static int fthd_fw_start_once(struct fthd_private *dev_priv)
{
	int ret;

	WRITE_ONCE(dev_priv->powered, true);
	fthd_iommu_clear(dev_priv);

	ret = fthd_hw_init(dev_priv);
	if (ret)
		goto fail;

	ret = fthd_firmware_start(dev_priv);
	if (ret)
		goto fail_firmware;

	ret = fthd_buffers_rebind(dev_priv);
	if (ret)
		goto fail_firmware;

	dev_info(&dev_priv->pdev->dev, "firmware started\n");
	return 0;

fail_firmware:
	fthd_dump_irq_state(dev_priv);
	fthd_stop_firmware(dev_priv);
fail:
	dev_err(&dev_priv->pdev->dev, "firmware start failed (%d)\n", ret);
	fthd_irq_disable(dev_priv);
	WRITE_ONCE(dev_priv->powered, false);
	synchronize_irq(dev_priv->pdev->irq);
	cancel_work_sync(&dev_priv->irq_work);
	isp_uninit(dev_priv);
	fthd_hw_deinit(dev_priv);
	fthd_buffers_forget(dev_priv);
	return ret;
}

static int fthd_fw_start(struct fthd_private *dev_priv)
{
	int ret = fthd_fw_start_once(dev_priv);

	if (ret) {
		dev_info(&dev_priv->pdev->dev, "retrying the firmware start\n");
		ret = fthd_fw_start_once(dev_priv);
	}
	return ret;
}

/* Stream start: camera powered (runtime PM reference) and firmware running. */
int fthd_stream_get(struct fthd_private *dev_priv)
{
	struct device *dev = &dev_priv->pdev->dev;
	int ret;

	ret = pm_runtime_resume_and_get(dev);
	if (ret)
		return ret;

	mutex_lock(&dev_priv->power_lock);
	ret = dev_priv->powered ? 0 : fthd_fw_start(dev_priv);
	mutex_unlock(&dev_priv->power_lock);
	if (ret)
		fthd_stream_put(dev_priv);
	return ret;
}

/* Stream stop: the camera is powered down after the autosuspend delay. */
void fthd_stream_put(struct fthd_private *dev_priv)
{
	struct device *dev = &dev_priv->pdev->dev;

	pm_runtime_mark_last_busy(dev);
	pm_runtime_put_autosuspend(dev);
}

static int fthd_runtime_suspend(struct device *dev)
{
	struct fthd_private *dev_priv = pci_get_drvdata(to_pci_dev(dev));

	mutex_lock(&dev_priv->power_lock);
	fthd_fw_stop(dev_priv);
	mutex_unlock(&dev_priv->power_lock);
	return 0;
}

static int fthd_runtime_resume(struct device *dev)
{
	/* the firmware is started by the stream that needs it (fthd_stream_get) */
	return 0;
}

static void fthd_pci_remove(struct pci_dev *pdev)
{
	struct fthd_private *dev_priv;

	/* the PCI core has runtime-resumed (powered up) the camera before calling us */
	dev_priv = pci_get_drvdata(pdev);
	if (!dev_priv) {
		pci_disable_device(pdev);
		return;
	}

	fthd_debugfs_exit(dev_priv);

	fthd_v4l2_unregister(dev_priv);

	mutex_lock(&dev_priv->power_lock);
	fthd_fw_stop(dev_priv);
	mutex_unlock(&dev_priv->power_lock);

	/* undo the runtime PM setup of probe */
	pm_runtime_dont_use_autosuspend(&pdev->dev);
	pm_runtime_get_noresume(&pdev->dev);
	pm_runtime_forbid(&pdev->dev);
	dev_pm_domain_set(&pdev->dev, NULL);

	fthd_irq_uninstall(dev_priv);

	cancel_work_sync(&dev_priv->irq_work);

	fthd_buffer_exit(dev_priv);

	pci_disable_msi(pdev);

	fthd_pci_unmap(dev_priv);

	pci_release_region(pdev, FTHD_PCI_S2_IO);
	pci_release_region(pdev, FTHD_PCI_S2_MEM);
	pci_release_region(pdev, FTHD_PCI_ISP_IO);

	pci_disable_device(pdev);
	/* leave it unpowered: powered across a warm reboot it was suspected of breaking Bluetooth */
	fthd_acpi_cmpe(pdev, 0);

	pci_set_drvdata(pdev, NULL);
	/* freed now, or when the last application closes the device */
	v4l2_device_put(&dev_priv->v4l2_dev);
}

/* Shutdown/reboot: make sure the camera is powered down. */
static void fthd_pci_shutdown(struct pci_dev *pdev)
{
	struct fthd_private *dev_priv = pci_get_drvdata(pdev);

	if (!dev_priv)
		return;
	mutex_lock(&dev_priv->power_lock);
	fthd_fw_stop(dev_priv);
	mutex_unlock(&dev_priv->power_lock);
	if (!pm_runtime_suspended(&pdev->dev))
		fthd_acpi_cmpe(pdev, 0);
}

static int fthd_pci_init(struct fthd_private *dev_priv)
{
	struct pci_dev *pdev = dev_priv->pdev;
	int ret;


	ret = pci_enable_device(pdev);
	if (ret) {
		dev_err(&pdev->dev, "Failed to enable device\n");
		return ret;
	}

	/* ASPM must be disabled on the device or it hangs while streaming */
	pci_disable_link_state(pdev, PCIE_LINK_STATE_L0S | PCIE_LINK_STATE_L1 |
			       PCIE_LINK_STATE_CLKPM);

	ret = fthd_pci_reserve_mem(dev_priv);
	if (ret)
		goto fail_enable;

	ret = pci_enable_msi(pdev);
	if (ret) {
		dev_err(&pdev->dev, "Failed to enable MSI\n");
		goto fail_reserve;
	}

	ret = fthd_irq_install(dev_priv);
	if (ret)
		goto fail_msi;

	ret = fthd_pci_set_dma_mask(dev_priv, 64);
	if (ret)
		ret = fthd_pci_set_dma_mask(dev_priv, 32);

	if (ret)
		goto fail_irq;

	dev_info(&pdev->dev, "Setting %ubit DMA mask\n", dev_priv->dma_mask);
#if LINUX_VERSION_CODE < KERNEL_VERSION(5,18,0)
	pci_set_consistent_dma_mask(pdev, DMA_BIT_MASK(dev_priv->dma_mask));
#else
	dma_set_coherent_mask(&pdev->dev, DMA_BIT_MASK(dev_priv->dma_mask));
#endif

	pci_set_master(pdev);
	pci_set_drvdata(pdev, dev_priv);
	return 0;

fail_irq:
	fthd_irq_uninstall(dev_priv);
fail_msi:
	pci_disable_msi(pdev);
fail_reserve:
	fthd_pci_unmap(dev_priv);
	pci_release_region(pdev, FTHD_PCI_S2_IO);
	pci_release_region(pdev, FTHD_PCI_S2_MEM);
	pci_release_region(pdev, FTHD_PCI_ISP_IO);
fail_enable:
	pci_disable_device(pdev);
	return ret;
}

static int fthd_firmware_start(struct fthd_private *dev_priv)
{
	int ret;

	ret = fthd_isp_cmd_start(dev_priv);
	if (ret)
		return ret;

	ret = fthd_isp_cmd_print_enable(dev_priv, 1);
	if (ret)
		return ret;

	ret = fthd_isp_cmd_camera_config(dev_priv);
	if (ret)
		return ret;

	ret = fthd_isp_cmd_channel_info(dev_priv);
	if (ret)
		return ret;

	return fthd_isp_cmd_set_loadfile(dev_priv);

}

static int fthd_pci_probe(struct pci_dev *pdev,
			  const struct pci_device_id *entry)
{
	struct fthd_private *dev_priv;
	int ret;

	dev_info(&pdev->dev, "Found FaceTime HD camera with device id: %x\n",
		 pdev->device);

	dev_priv = kzalloc(sizeof(struct fthd_private), GFP_KERNEL);
	if (!dev_priv) {
		dev_err(&pdev->dev, "Failed to allocate memory\n");
		return -ENOMEM;
	}

	dev_priv->ddr_model = 4;
	dev_priv->ddr_speed = 450;
	dev_priv->frametime = 33; /* 30 fps */
	dev_priv->ae_priority = true;

	spin_lock_init(&dev_priv->io_lock);
	spin_lock_init(&dev_priv->buf_lock);
	INIT_LIST_HEAD(&dev_priv->shared_objs);
	mutex_init(&dev_priv->vb2_queue_lock);
	mutex_init(&dev_priv->power_lock);

	mutex_init(&dev_priv->ioctl_lock);
	INIT_LIST_HEAD(&dev_priv->buffer_queue);
	INIT_WORK(&dev_priv->irq_work, fthd_irq_work);

	dev_priv->pdev = pdev;

	/* it may have been powered down by a previous instance of the driver */
	fthd_cmpe_on(dev_priv);

	ret = fthd_pci_init(dev_priv);
	if (ret)
		goto fail_work;

	ret = fthd_buffer_init(dev_priv);
	if (ret)
		goto fail_pci;

	ret = fthd_v4l2_register(dev_priv);
	if (ret)
		goto fail_buffer;

	ret = fthd_debugfs_init(dev_priv);
	if (ret)
		goto fail_v4l2;

	/*
	 * Runtime PM. The PCI core holds two references here (pci_pm_init's forbid and
	 * local_pci_probe's get): allow drops the first, put_autosuspend the second, so the
	 * camera powers down poweroff_delay_ms from now. remove() takes them back.
	 */
	dev_priv->pm_domain.ops = *pdev->dev.bus->pm;
	dev_priv->pm_domain.ops.runtime_suspend = fthd_domain_runtime_suspend;
	dev_priv->pm_domain.ops.runtime_resume = fthd_domain_runtime_resume;
	dev_pm_domain_set(&pdev->dev, &dev_priv->pm_domain);
	pm_runtime_set_autosuspend_delay(&pdev->dev, poweroff_delay_ms);
	pm_runtime_use_autosuspend(&pdev->dev);
	pm_runtime_allow(&pdev->dev);
	pm_runtime_put_autosuspend(&pdev->dev);

	dev_info(&pdev->dev, "ready; the camera is powered only while in use (runtime PM)\n");
	return 0;
fail_v4l2:
	fthd_v4l2_unregister(dev_priv);
fail_buffer:
	fthd_buffer_exit(dev_priv);
fail_pci:
	fthd_irq_uninstall(dev_priv);
	pci_disable_msi(pdev);
	fthd_pci_unmap(dev_priv);
	pci_release_region(pdev, FTHD_PCI_S2_IO);
	pci_release_region(pdev, FTHD_PCI_S2_MEM);
	pci_release_region(pdev, FTHD_PCI_ISP_IO);
	pci_disable_device(pdev);

fail_work:
	cancel_work_sync(&dev_priv->irq_work);
	fthd_acpi_cmpe(pdev, 0);
	pci_set_drvdata(pdev, NULL);
	if (dev_priv->v4l2_dev.release)
		v4l2_device_put(&dev_priv->v4l2_dev);
	else
		kfree(dev_priv);
	return ret;
}

/*
 * System sleep. Camera off (runtime-suspended): the PCI core skips it entirely
 * (direct-complete) and these are not called. Camera in use: an application streaming gets
 * its buffers back with an error (it restarts the stream, which starts the firmware again);
 * the firmware is stopped and the PCI core suspends and resumes the powered device normally.
 */
static int fthd_suspend(struct device *dev)
{
	struct fthd_private *dev_priv = pci_get_drvdata(to_pci_dev(dev));
	int i;

	if (!dev_priv)
		return 0;

	mutex_lock(&dev_priv->power_lock);
	if (dev_priv->streaming) {
		for (i = 0; i < FTHD_BUFFERS; i++)
			fthd_ctx_done(dev_priv, dev_priv->h2t_bufs + i, VB2_BUF_STATE_ERROR);
		vb2_queue_error(&dev_priv->vb2_queue);
		dev_priv->streaming = false;
	}
	fthd_fw_stop(dev_priv);
	mutex_unlock(&dev_priv->power_lock);
	return 0;
}

static int fthd_resume(struct device *dev)
{
	return 0;
}

static const struct dev_pm_ops fthd_pm_ops = {
	SYSTEM_SLEEP_PM_OPS(fthd_suspend, fthd_resume)
	RUNTIME_PM_OPS(fthd_runtime_suspend, fthd_runtime_resume, NULL)
};

static const struct pci_device_id fthd_pci_id_table[] = {
	{ PCI_DEVICE(0x14e4, 0x1570), 4 },
	{ 0, },
};

static struct pci_driver fthd_pci_driver = {
	.name = KBUILD_MODNAME,
	.probe = fthd_pci_probe,
	.remove = fthd_pci_remove,
	.shutdown = fthd_pci_shutdown,
	.id_table = fthd_pci_id_table,
	.driver.pm = pm_ptr(&fthd_pm_ops),
};

static int __init fthd_init(void)
{
	return pci_register_driver(&fthd_pci_driver);
}

static void __exit fthd_exit(void)
{
	pci_unregister_driver(&fthd_pci_driver);
}

module_init(fthd_init);
module_exit(fthd_exit);

MODULE_FIRMWARE("facetimehd/firmware.bin");
MODULE_DEVICE_TABLE(pci, fthd_pci_id_table);
MODULE_AUTHOR("Patrik Jakobsson <patrik.r.jakobsson@gmail.com>");
MODULE_DESCRIPTION("FacetimeHD camera driver");
MODULE_LICENSE("GPL");
MODULE_VERSION("0.7.0.1-maclinux.11");
