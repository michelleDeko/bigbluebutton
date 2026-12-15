
case "$1" in
  configure|upgrade|1|2)

  # bbb-web calls convert.sh
  if [ ! -L /usr/share/bbb-libreoffice-conversion/convert.sh ]; then
    ln -s /usr/share/bbb-libreoffice-conversion/convert-local.sh /usr/share/bbb-libreoffice-conversion/convert.sh
  fi

  # The speaker notes scripts are mounted into the sandbox, so only root may change them
  chown -R root:root /usr/share/bbb-libreoffice/speaker-notes
  chmod 0755 /usr/share/bbb-libreoffice/speaker-notes
  chmod 0644 /usr/share/bbb-libreoffice/speaker-notes/*

  # Left over from bbb-libreoffice-docker: the sudo rule for docker run is not needed
  rm -f /etc/sudoers.d/zzz-bbb-docker-libreoffice

  # bubblewrap needs unprivileged user namespaces (Debian enables them by default)
  if [ "$(sysctl -n kernel.unprivileged_userns_clone 2>/dev/null || echo 1)" != "1" ]; then
    echo "WARNING: kernel.unprivileged_userns_clone is 0; presentation conversion needs it set to 1" >&2
  fi
  ;;

  abort-upgrade|abort-remove|abort-deconfigure)
  ;;

  *)
    echo "postinst called with unknown argument \`$1'" >&2
    exit 1
  ;;
esac

exit 0
