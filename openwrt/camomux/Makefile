include $(TOPDIR)/rules.mk

PKG_NAME:=camomux
PKG_VERSION:=0.1.0
PKG_RELEASE:=3

include $(INCLUDE_DIR)/package.mk

define Package/camomux
  SECTION:=net
  PKGARCH:=all
  CATEGORY:=Network
  TITLE:=CamoMux VPN profiles
  EXTRA_DEPENDS:=sing-box (>=1.13.0), kmod-tun (>=1), ucode (>=1), ucode-mod-uci (>=1)
endef

define Build/Compile
endef

define Package/camomux/conffiles
/etc/config/camomux
endef

define Package/camomux/install
	$(CP) ./files/* $(1)/
	chmod 0600 $(1)/etc/config/camomux
endef

$(eval $(call BuildPackage,camomux))
