ENABLE_VENDOR_CUTTLEFISH := true

ifeq ($(ENABLE_VENDOR_CUTTLEFISH), true)
TARGET_SINGLE_TREE := true
endif

include device/qcom/gen4_gvm/gen4_gvm.mk

TARGET_BOARD_PLATFORM        := auto_gen
TARGET_BOOTLOADER_BOARD_NAME := auto_gen
TARGET_BOARD_TYPE            := auto
TARGET_BOARD_SUFFIX          := _prime

# Override KERNEL_MODULES_OUT: gen4_gvm.mk evaluates it using $(TARGET_BOARD_PLATFORM)
# which was gen4_gvm at that point; re-evaluate now with auto_gen_prime's platform settings
KERNEL_MODULES_OUT := out/target/product/$(TARGET_BOARD_PLATFORM)$(TARGET_BOARD_SUFFIX)$(TARGET_BOARD_DERIVATIVE_SUFFIX)/$(KERNEL_MODULES_INSTALL)/lib/modules

PRODUCT_NAME   := auto_gen_prime
PRODUCT_DEVICE := auto_gen_prime
PRODUCT_BRAND  := qti
PRODUCT_MODEL  := auto_gen_prime for arm64

ifeq ($(ENABLE_VENDOR_CUTTLEFISH), true)

# Disable GAS. It adds PRODUCT_PACKAGE_OVERLAYS which results in endless boot animation.
TARGET_USES_GAS := false

# Disable QTI AIDL VHAL - Cuttlefish provides its own VHAL via APEX
# Prevents VINTF conflict: IVehicle/default @4 (QTI) vs @3 (Cuttlefish)
ENABLE_AIDL_VHAL := false

# This is not supported yet, disable to avoid endless loop animation.
LOCAL_ENABLE_OEMLOCK := false

# Gen GVM BoardConfig.mk sets this variable but it is used before assignment. If set,
# it also sets BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT, which is required for
# LA Prime to boot at all (Cuttlefish also sets it).
TARGET_NO_RECOVERY := true

TARGET_USES_QMAA_OVERRIDE_AUDIO := false

BOARD_DYNAMIC_PARTITION_ENABLE := true

# Clear gen4_gvm product configuration. Cuttlefish aosp_cf.mk below provides the
# PRODUCT variables for the virtual device.
PRODUCT_PACKAGES :=
PRODUCT_PACKAGES_DEBUG :=
PRODUCT_VENDOR_PROPERTIES :=
PRODUCT_MANUFACTURER :=
# Remove ro.soc.manufacturer set by gen4_gvm.mk to avoid duplicate with Cuttlefish config
PRODUCT_PROPERTY_OVERRIDES := $(filter-out ro.soc.manufacturer=%,$(PRODUCT_PROPERTY_OVERRIDES))
# Remove inheritance to avoid ro.hardware.egl duplicate with BoardConfig.
PRODUCT_PROPERTY_OVERRIDES := $(filter-out @%vendor/adreno-product.mk,$(PRODUCT_PROPERTY_OVERRIDES))
# Remove inheritance to avoid copying android.hardware.audio.pro.xml (prevents booting to UI).
PRODUCT_COPY_FILES := $(filter-out @%vendor/audio_ar_vendor_product.mk,$(PRODUCT_COPY_FILES))

SOONG_CONFIG_NAMESPACES += wpa_supplicant_8
SOONG_CONFIG_wpa_supplicant_8 += enable_vendor_aidl
SOONG_CONFIG_wpa_supplicant_8_enable_vendor_aidl := false
SOONG_CONFIG_wpa_supplicant_8 += exclude_qca_defaults
SOONG_CONFIG_wpa_supplicant_8_exclude_qca_defaults := true

# Prevent Trusty VM from being enabled by Cuttlefish device.mk (TRUSTY_SYSTEM_VM ?= ...)
TRUSTY_SYSTEM_VM :=

# Use the in-guest fake VHAL. The Cuttlefish VHAL requires a host-side
# vhal_proxy_server, which PVM does not always have.
LOCAL_VHAL_PRODUCT_PACKAGE := android.hardware.automotive.vehicle@V4-default-service

# EVS HAL configuration for V4L2-based VirtIO Camera feature.
#  * PRODUCT_COPY_FILES must be placed before Cuttlefish is inherited because it prioritizes
#    the first mentioned file and Cuttlesfish provides incompatible config_override.json.
#  * android.hardware.automotive.evs-v4l2 implements IEvsEnumerator/hw/1 and works with V4L2 cameras.
#  * ENABLE_MOCK_EVSHAL as false disables init.evs.rc from Cuttlefish and uses the default .rc file.
#    If set to true, init.evs.rc provided by Cuttlefish launches evsmangerd with IEvsEnumerator/hw/0,
#    which does not use V4L2 cameras. This causes the output to fallback to "no signal" pattern.
ENABLE_MOCK_EVSHAL := false
PRODUCT_PACKAGES += android.hardware.automotive.evs-v4l2
PRODUCT_COPY_FILES += device/qcom/auto_gen_prime/product_files/etc/automotive/evs/evs_config_override.json:${TARGET_COPY_OUT_VENDOR}/etc/automotive/evs/config_override.json

# Enable the AOSP External Camera HAL (AIDL V1).
# Pairs with the virtio-camera kernel module which exposes /dev/video0
# as a V4L2 capture node. ExternalCameraProvider scans /dev/video* via
# inotify and checks V4L2_CAP_VIDEO_CAPTURE on each node.
PRODUCT_PACKAGES += android.hardware.camera.provider-V1-external-service
# Declare external camera feature so PackageManager exposes FEATURE_CAMERA_EXTERNAL to apps.
# Install vendor-specific external_camera_config.xml. The default HAL table (ExternalCameraUtils.cpp)
# caps at 1920x1080@5fps and drops any larger resolution; the virtio-camera backend exposes 1920x1536,
# so we extend the FpsList to cover it.
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.camera.external.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.external.xml \
    device/qcom/auto_gen_prime/camera/external_camera_config.xml:$(TARGET_COPY_OUT_VENDOR)/etc/external_camera_config.xml
# Hint to the camera framework that only external cameras are present.
PRODUCT_VENDOR_PROPERTIES += ro.vendor.camera.config=external

# Camera2: use only the External Camera HAL on /dev/video0, no emulated test-pattern cameras.
# The emulated-camera block in device/google/cuttlefish/shared/auto/device_vendor.mk also set
# ENABLE_CAMERA_SERVICE; without it car_base.mk disables cameraserver (config.disable_cameraservice=true)
# and adds HideCameraApps.
USE_EMULATED_CAMERA2_HAL_AUTO := false
ENABLE_CAMERA_SERVICE := true

# AutoGenPrime has no supported UWB/HVC transport.  Set this before the
# Cuttlefish product is inherited so it omits the UWB APEX and related files.
CF_VENDOR_NO_UWB := true


$(call inherit-product, device/google/cuttlefish/vsoc_arm64_only/auto/aosp_cf.mk)

# Cuttlefish fstab configuration
PRODUCT_COPY_FILES += \
    device/qcom/auto_gen_prime/fstab.cf.f2fs.hctr2:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.qcom \
    device/qcom/auto_gen_prime/fstab.cf.f2fs.hctr2:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.qcom

# Copy as init.qcom.rc. The init process auto-loads only init.{androidboot.hardware}.rc from /vendor/etc/init/hw.
PRODUCT_COPY_FILES += device/qcom/auto_gen_prime/init.target.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.qcom.rc

# Install the V4L2 codec setup script invoked by virtio_video_setup service.
PRODUCT_COPY_FILES += device/qcom/auto_gen_prime/video/virtio_video_setup.sh:$(TARGET_COPY_OUT_VENDOR)/bin/virtio_video_setup.sh
PRODUCT_VENDOR_PROPERTIES += ro.vendor.disable_rename_eth0=1
PRODUCT_PRODUCT_PROPERTIES += persist.adb.tcp.port=5555
PRODUCT_PRODUCT_PROPERTIES += service.adb.listen_addrs=tcp:5555
PRODUCT_VENDOR_PROPERTIES += persist.vendor.usb.config=adb
PRODUCT_VENDOR_PROPERTIES += ro.egl.apex=com.qcom.prime.graphics
PRODUCT_VENDOR_PROPERTIES += ro.vulkan.apex=com.qcom.prime.graphics

# VirtIO Mesa graphics APEX definition.
PRODUCT_SOONG_NAMESPACES += external/virtio/mesa3d/apex

# Use VirtIO-local minigbm inside an override of the inherited Cuttlefish
# gralloc APEX. Do not install its mapper directly to /vendor/lib*/hw,
# otherwise it conflicts with the inherited root external/minigbm mapper.
PRODUCT_PACKAGES += com.qcom.prime.graphics

# Use DMA-BUF heaps for gralloc buffer allocation.
PRODUCT_VENDOR_PROPERTIES += vendor.gralloc.use_dma_buf_heaps=1

# Do not include Cuttlefish ranchu Vulkan apex on this target. We ship
# virtio-based Mesa Vulkan instead.
TARGET_VULKAN_SUPPORT := false

# Add QC VirtIO kernel drivers from the corresponding component.
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_can_product.mk)
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_spi_product.mk)
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_rtc_product.mk)
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_usb_product.mk)
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_video_product.mk)
$(call inherit-product-if-exists, vendor/qcom/defs/product-defs/vendor/virtio_camera_product.mk)

# Codec2 HAL - v4l2_codec2 (AIDL)
# Add the folder to the namespace.
PRODUCT_SOONG_NAMESPACES += vendor/qcom/opensource/virtio/v4l2_codec2

# Add the build targets.
PRODUCT_PACKAGES += \
    android.hardware.media.c2-service-v4l2 \
    libc2plugin_store

PRODUCT_PACKAGES += CneEthernetOverlay

# Install media_codecs_c2.xml and media_codecs_performance_c2.xml.
PRODUCT_COPY_FILES += \
    device/qcom/auto_gen_prime/media_codecs_c2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_c2.xml \
    device/qcom/auto_gen_prime/media_codecs_performance_c2.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance_c2.xml

# Set the maximum concurrent instances for decoder/encoder.
# Should match "concurrent-instances" in media_codecs_c2.xml.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.vendor.v4l2_codec2.decode_concurrent_instances=8 \
    ro.vendor.v4l2_codec2.encode_concurrent_instances=8

# Set dmabuf usage for input/output queues.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.vendor.v4l2_codec2.decoder.use_dmabuf_inputqueue=false \
    ro.vendor.v4l2_codec2.decoder.use_dmabuf_outputqueue=true \
    ro.vendor.v4l2_codec2.encoder.use_dmabuf_inputqueue=true \
    ro.vendor.v4l2_codec2.encoder.use_dmabuf_outputqueue=false

# Codec2.0 poolMask:
#   ION(16)
#   BUFFERQUEUE(18)
#   BLOB(19)
#   V4L2_BUFFERQUEUE(20)
#   V4L2_BUFFERPOOL(21)
#   SECURE_LINEAR(22)
#   SECURE_GRAPHIC(23)
#
# For linear buffer allocation with ION: 0xf50000
PRODUCT_PROPERTY_OVERRIDES += \
    debug.stagefright.c2-poolmask=0xf50000

# Install extended seccomp policy for codec2.
PRODUCT_COPY_FILES += \
    device/qcom/auto_gen_prime/codec2.vendor.ext.policy:$(TARGET_COPY_OUT_VENDOR)/etc/seccomp_policy/android.hardware.media.c2-extended-seccomp_policy

# Install media_codecs_custom.xml and media_codecs_performance_custom.xml.
PRODUCT_COPY_FILES += \
    device/qcom/auto_gen_prime/media_codecs_custom.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_custom.xml \
    device/qcom/auto_gen_prime/media_codecs_performance_custom.xml:$(TARGET_COPY_OUT_VENDOR)/etc/media_codecs_performance_custom.xml

# Use custom XML media codecs configuration files.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.media.xml_variant.codecs=_custom \
    ro.media.xml_variant.codecs_performance=_custom

# Select AIDL HAL in the media framework.
PRODUCT_PROPERTY_OVERRIDES += \
    media.c2.hal.selection=aidl

# Allow input surface creation in the application process.
PRODUCT_PROPERTY_OVERRIDES += \
    debug.stagefright.c2inputsurface=-1

endif #end of ENABLE_VENDOR_CUTTLEFISH
