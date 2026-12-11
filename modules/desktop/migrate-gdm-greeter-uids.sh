# A live switch can install the unit while the graphical session is running.
if systemctl is-active --quiet display-manager.service; then
  exit 0
fi

# Read the local accounts together, including any other owner of these UIDs.
layout=$(awk -F: '
  $3 >= 60578 && $3 <= 60582 || $1 ~ /^gdm-greeter(-[2-5])?$/ {
    uid[$1] = $3
    count++
  }
  END {
    if (count == 5)
      print uid["gdm-greeter"], uid["gdm-greeter-2"], uid["gdm-greeter-3"], uid["gdm-greeter-4"], uid["gdm-greeter-5"]
  }
' /etc/passwd)

# Each successful move frees the next UID. Resume at that step after interruption.
case "$layout" in
  "60578 60580 60581 60582 60582") usermod -u 60579 gdm-greeter-2 ;&
  "60578 60579 60581 60582 60582") usermod -u 60580 gdm-greeter-3 ;&
  "60578 60579 60580 60582 60582") usermod -u 60581 gdm-greeter-4 ;;
  "60578 60579 60580 60581 60582") ;;
  *) echo "Skipping GDM UID migration: unrecognized account layout" >&2 ;;
esac
