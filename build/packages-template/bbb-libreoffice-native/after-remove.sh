
if [ "$1" = "remove" ] || [ "$1" = "purge" ] || [ "$1" = "0" ]; then
  if [ -L /usr/share/bbb-libreoffice-conversion/convert.sh ]; then
    rm -f /usr/share/bbb-libreoffice-conversion/convert.sh
  fi
fi
