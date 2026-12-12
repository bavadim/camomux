include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-camomux
PKG_VERSION:=0.1.0
PKG_RELEASE:=3

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-camomux
  SECTION:=net
  PKGARCH:=all
  CATEGORY:=Network
  TITLE:=LuCI for CamoMux
  EXTRA_DEPENDS:=camomux (>=0.1.0), luci-base (>=1)
endef

define Build/Compile
endef

define Package/luci-app-camomux/install
	$(CP) ./files/* $(1)/
endef

$(eval $(call BuildPackage,luci-app-camomux))
