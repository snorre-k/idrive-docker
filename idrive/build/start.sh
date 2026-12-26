#!/usr/bin/env bash

# Set Timezone from $TZ environment variable
if [ "$TZ" ]; then
  # Check if timezone exists in /usr/share/zoneinfo folder
  if [ -f "/usr/share/zoneinfo/$TZ" ]; then
    # create /etc/localtime link
    if ln -sf /usr/share/zoneinfo/$TZ /etc/localtime; then
      dpkg-reconfigure -f noninteractive tzdata
    fi
  fi
fi

# Copy binaries in /opt/IDriveForLinux/idriveIt.orig to original location
cp -a /opt/IDriveForLinux/idriveIt.orig/idevsutil* /opt/IDriveForLinux/idriveIt/

# IDrive 3.18 uses /root/.config/idrive, which is a link to .config/idrive on the volume. Move the
# data of older versions there: IDrive's own migration loses the schedule in a container.
BASE=/opt/IDriveForLinux/idriveIt
NEW="$BASE/.config/idrive"
mkdir -p "$NEW/cache"
chmod 700 "$BASE/.config" "$NEW"
if [ -d "$BASE/user_profile" ]; then
  if mountpoint -q "$BASE/user_profile" || mountpoint -q "$BASE/cache" || mountpoint -q "$BASE/idrivecrontab.json"; then
    echo "ERROR: iDrive 3.18 stores its data in a new folder. Mount the whole config folder to $BASE"
    echo "       instead of cache, user_profile and idrivecrontab.json separately. Nothing was changed."
    exit 1
  fi
  echo "Moving the iDrive settings to the folder used since version 3.18"
  [ -s "$BASE/idrivecrontab.json" ] && mv -n "$BASE/idrivecrontab.json" "$NEW/"
  for f in idriveuser.txt proxy.info bwrate.json language.txt theme.txt; do
    [ -e "$BASE/cache/$f" ] && mv -n "$BASE/cache/$f" "$NEW/cache/"
  done
  find "$BASE/user_profile/root" -mindepth 1 -maxdepth 1 -exec mv -n -t "$NEW" {} +
  # Out of the way, or IDrive starts its own migration
  mv "$BASE/user_profile" "$BASE/user_profile.old-$(date +%s)"
  # Corrects the paths saved in the settings
  /opt/IDriveForLinux/bin/idrive --utilities MIGRATETOHOME >/dev/null 2>&1
fi

# Entrypoint for idrive
echo "iDrive start.."

# Handler
exit_handler() {
  echo "iDrive stop..."
  exit 0
}

# Exit trap
trap 'kill ${!}; exit_handler' EXIT

# Start IDrive CRON in background
/opt/IDriveForLinux/bin/idrive --cron 1>/dev/null 2>/dev/null &
pid="$!"

# Persist till Signal
while true
do
  tail -f /dev/null & wait $!
done

