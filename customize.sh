#!/system/bin/sh
ui_print "- Установка модуля П.У.Т.Ь. v2.1 (Hybrid Router)..."
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/scripts/put_ctl.sh" 0 0 0755
[ -f "$MODPATH/system/bin/sing-box" ] && set_perm "$MODPATH/system/bin/sing-box" 0 0 0755
ui_print "- Права доступа и профиль настроены"
