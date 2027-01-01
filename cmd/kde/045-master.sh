for i in 1; do vm 'cat /sys/kernel/debug/dri/*/clients; grep -iE "drm" /root/.local/share/logs/RustDesk/*/*CURRENT.log | tail -20 | cut -c1-220'; done
