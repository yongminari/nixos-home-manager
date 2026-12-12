{
  xdg.configFile = {
    # 그래프가 유휴 상태일 때 음원에 맞춰 샘플레이트를 전환합니다.
    "pipewire/pipewire.conf.d/60-audio-rates.conf".text = ''
      context.properties = {
        default.clock.allowed-rates = [ 48000 44100 88200 96000 176400 192000 32000 ]
      }
    '';

    "wireplumber/wireplumber.conf.d/60-srs-x99.conf".text = ''
      monitor.alsa.rules = [
        {
          matches = [ { node.name = "~alsa_output[.]usb-Sony_Sony_Audio_B88687F4F76E-00[.].*" } ]
          actions = {
            update-props = {
              node.description = "SRS-X99 (USB-B)"
              priority.session = 1200
              audio.format = "S32LE"
            }
          }
        }
      ]

      # USB 분리 시 같은 스피커의 Bluetooth 출력으로 자동 전환하지 않습니다.
      monitor.bluez.rules = [
        {
          matches = [ { device.name = "bluez_card.B8_86_87_F4_F7_6E" } ]
          actions = { update-props = { device.disabled = true } }
        }
      ]
    '';
  };
}
