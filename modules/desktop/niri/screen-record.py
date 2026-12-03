import json
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

import dbus
import gi

gi.require_version("Gst", "1.0")
from gi.repository import Gst


def niri(query):
    return json.loads(subprocess.check_output(["niri", "msg", "-j", query]))


def notify(message):
    subprocess.run(["notify-send", "화면 녹화", message], check=False)


def select_targets(mode):
    if mode == "window":
        window = niri("focused-window")
        if not window:
            raise ValueError("포커스된 창이 없습니다.")
        width, height = window["layout"]["window_size"]
        return [(window["id"], 0, 0, width, height)], width, height

    outputs = [niri("focused-output")] if mode == "monitor" else niri("outputs").values()
    targets = []
    for output in outputs:
        if output and (rect := output.get("logical")):
            targets.append((output["name"], rect["x"], rect["y"], rect["width"], rect["height"]))
    if not targets:
        raise ValueError("활성 모니터가 없습니다.")

    if mode == "region":
        selected = subprocess.run(["slurp", "-f", "%x %y %w %h"], capture_output=True, text=True)
        if selected.returncode:
            raise KeyboardInterrupt
        left, top, width, height = map(int, selected.stdout.split())
    else:
        left = min(x for _, x, y, w, h in targets)
        top = min(y for _, x, y, w, h in targets)
        width = max(x + w for _, x, y, w, h in targets) - left
        height = max(y + h for _, x, y, w, h in targets) - top
    visible = [
        (name, x - left, y - top, w, h)
        for name, x, y, w, h in targets
        if x < left + width and x + w > left and y < top + height and y + h > top
    ]
    if not visible:
        raise ValueError("선택 영역에 모니터가 없습니다.")
    return visible, width, height


def open_streams(session, targets):
    streams = []
    for target, *_ in targets:
        props = {"cursor-mode": dbus.UInt32(1)}
        if isinstance(target, int):
            props["window-id"] = dbus.UInt64(target)
            path = session.RecordWindow(props)
        else:
            path = session.RecordMonitor(target, props)
        streams.append(int(path.rsplit("/u", 1)[1]))
    session.Start()
    for _ in range(80):
        nodes = {cast["stream_id"]: cast["pw_node_id"] for cast in niri("casts")}
        if all(nodes.get(s) is not None for s in streams):
            return [nodes[s] for s in streams]
        time.sleep(0.1)
    raise RuntimeError("Niri가 녹화 스트림을 열지 못했습니다.")


def timestamp_frame(element, buffer):
    # Niri can send consecutive images with the same PipeWire PTS. Stamp each
    # input on the shared pipeline clock before it enters the compositor queue.
    buffer.pts = element.get_current_running_time()


def run_pipeline(parts, count):
    Gst.init(None)
    pipeline = Gst.parse_launch(" ".join(parts))
    pipeline.use_clock(Gst.SystemClock.obtain())
    for index in range(count):
        pipeline.get_by_name(f"timestamp{index}").connect("handoff", timestamp_frame)
    bus = pipeline.get_bus()
    events = Gst.MessageType.ERROR | Gst.MessageType.EOS
    try:
        pipeline.set_state(Gst.State.PLAYING)
        announced = False
        started = time.monotonic()
        while True:
            try:
                message = bus.timed_pop_filtered(Gst.SECOND // 5, events)
                if not announced and time.monotonic() - started >= 1:
                    notify("녹화 중 · Super+Ctrl+5로 종료")
                    announced = True
            except KeyboardInterrupt:
                pipeline.send_event(Gst.Event.new_eos())
                message = bus.timed_pop_filtered(12 * Gst.SECOND, events)
                if message is None:
                    raise RuntimeError("녹화 종료 시간이 초과되었습니다.")
            if message is not None:
                if message.type == Gst.MessageType.ERROR:
                    error, detail = message.parse_error()
                    raise RuntimeError(f"{error.message} ({detail})")
                return
    finally:
        pipeline.set_state(Gst.State.NULL)


def record(mode):
    targets, width, height = select_targets(mode)
    bus = dbus.SessionBus()
    service = "org.gnome.Mutter.ScreenCast"
    root = bus.get_object(service, "/org/gnome/Mutter/ScreenCast")
    session_path = dbus.Interface(root, service).CreateSession({})
    session = dbus.Interface(bus.get_object(service, session_path), service + ".Session")
    try:
        nodes = open_streams(session, targets)
        directory = Path.home() / "Videos" / "Recordings"
        directory.mkdir(parents=True, exist_ok=True)
        filename = directory / f"{datetime.now():%Y-%m-%d_%H-%M-%S_%f}-{mode}.mkv"
        # I420 needs even dimensions. Round down to stay inside the selection.
        width, height = width // 2 * 2, height // 2 * 2
        if min(width, height) < 2:
            raise ValueError("녹화 영역은 가로·세로 2픽셀 이상이어야 합니다.")
        pipeline = ["compositor", "name=mix", "background=black"]
        for i, (_, x, y, w, h) in enumerate(targets):
            pipeline.extend([f"sink_{i}::xpos={x}", f"sink_{i}::ypos={y}",
                             f"sink_{i}::width={w}", f"sink_{i}::height={h}"])
        pipeline.extend(["!", f"video/x-raw,format=I420,width={width},height={height},framerate=30/1",
                         "!", "x264enc", "speed-preset=ultrafast", "tune=zerolatency",
                         "pass=qual", "quantizer=20", "!", "matroskamux", "!", "filesink",
                         f"location={json.dumps(str(filename), ensure_ascii=False)}"])
        for i, node in enumerate(nodes):
            pipeline.extend([
                "pipewiresrc", f"path={node}", "do-timestamp=true",
                "!", "identity", f"name=timestamp{i}", "!", "queue",
                "!", "glupload", "!", "glcolorconvert", "!", "gldownload",
                "!", "video/x-raw,format=RGBA", "!", "videoconvert", "!", f"mix.sink_{i}",
            ])
        try:
            run_pipeline(pipeline, len(nodes))
        finally:
            if filename.exists() and not filename.stat().st_size:
                filename.unlink()
        if not filename.exists():
            raise RuntimeError("영상 저장에 실패했습니다. journalctl --user -u niri-screen-record에서 확인하세요.")
        notify(f"저장 완료 · {filename}")
    finally:
        session.Stop()


if __name__ == "__main__":
    try:
        record(sys.argv[1])
    except KeyboardInterrupt:
        pass
    except Exception as error:
        notify(str(error))
        raise
