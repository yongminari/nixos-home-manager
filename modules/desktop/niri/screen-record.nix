{ pkgs, lib }:

let
  python = pkgs.python3.withPackages (ps: [ ps.dbus-python ps.pygobject3 ]);
  plugins = with pkgs; [ pipewire gst_all_1.gstreamer.out gst_all_1.gst-plugins-base gst_all_1.gst-plugins-good gst_all_1.gst-plugins-ugly ];
in
pkgs.writeShellApplication {
  name = "screen-record";
  runtimeInputs = with pkgs; [ libnotify niri slurp systemd ];
  text = ''
    unit=niri-screen-record.service
    case "''${1:-}" in
      stop) exec systemctl --user stop "$unit" ;;
      all|monitor|window|region) ;;
      *) echo "Usage: screen-record {all|monitor|window|region|stop}" >&2; exit 2 ;;
    esac
    if ! systemd-run --user --quiet --collect --unit="$unit" \
      --property=KillMode=mixed --property=KillSignal=SIGINT --property=TimeoutStopSec=20 \
      --property=UMask=0077 --property=PartOf=graphical-session.target --setenv=PATH --setenv=NIRI_SOCKET \
      --setenv=GI_TYPELIB_PATH=${pkgs.gst_all_1.gstreamer.out}/lib/girepository-1.0 \
      --setenv=WAYLAND_DISPLAY --setenv=GST_PLUGIN_SYSTEM_PATH_1_0=${lib.makeSearchPath "lib/gstreamer-1.0" plugins} \
      ${python}/bin/python ${./screen-record.py} "$1"; then
      notify-send '화면 녹화' '시작할 수 없습니다. 진행 중인 녹화가 있는지 확인하세요.'
      exit 1
    fi
  '';
}
