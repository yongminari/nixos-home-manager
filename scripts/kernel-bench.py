"""Compare two ai-x1-pro boots using the same Nix perf output."""
import json
import os
import platform
import statistics
import subprocess
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/benchmarks/ai-x1-pro"
PERF = "/nix/store/50gh24r9zpc78s91skxzg5y2m4x3ly9b-perf-linux-7.4"
VERSIONS = ("7.3.9", "7.4.0")
TESTS = {
    "getppid": ("0", "syscall basic -l 15000000"),
    "pipe": ("0,1", "sched pipe -l 400000"),
    "messaging": ("0-23", "sched messaging -g 4 -l 4000"),
    "memcpy": ("0", "mem memcpy -s 128MB -l 96 -f default"),
}


def measure(name):
    cpus, args = TESTS[name]
    cmd = ["taskset", "-c", cpus, PERF + "/bin/perf", "bench", "-f", "simple"]
    output = subprocess.check_output(cmd + args.split(), text=True)
    return float(output.strip().splitlines()[-1])


def report():
    runs = {}
    for version in VERSIONS:
        path = OUT / f"{version}.json"
        if path.exists():
            runs[version] = json.loads(path.read_text())
    lines = ["# ai-x1-pro 커널 벤치마크", "",
             "예열 1회 후 9회 측정한 중앙값 [최솟값–최댓값]입니다. "
             "변화율은 7.3.9 대비 7.4.0의 처리량 증가율이며 양수가 개선입니다.", "",
             "| 항목 | 7.3.9 | 7.4.0 | 처리량 변화 |",
             "| --- | ---: | ---: | ---: |"]
    for name in TESTS:
        copy = name == "memcpy"
        row = [name + (" (GiB/s)" if copy else " (초)")]
        medians = []
        for version in VERSIONS:
            if version not in runs:
                row.append("미측정")
                continue
            values = [x / (2**30 if copy else 1) for x in runs[version]["samples"][name]]
            mid = statistics.median(values)
            medians.append(mid)
            row.append(f"{mid:.3f} [{min(values):.3f}–{max(values):.3f}]")
        change = "—"
        if len(medians) == 2:
            old, new = medians
            change = f"{100 * ((new / old if copy else old / new) - 1):+.1f}%"
        lines.append("| " + " | ".join(row + [change]) + " |")
    lines.append("")
    for version, run in runs.items():
        lines.append(f"- [{version} 원자료]({version}.json) · {run['date']} · {run['system']}")
    lines.extend(["", "시간은 짧을수록, 복사 처리량은 높을수록 좋습니다. "
                  "세대별 시스템 패키지와 백그라운드 부하도 영향을 줍니다. "
                  "memcpy는 사용자 공간 비교용입니다. [측정 방법](README.md)", ""])
    (OUT / "results.md").write_text("\n".join(lines))


if __name__ == "__main__":
    version = platform.release()
    if platform.node() != "ai-x1-pro" or version not in VERSIONS:
        raise SystemExit("ai-x1-pro의 7.3.9 또는 7.4.0에서 실행하세요.")
    path = OUT / f"{version}.json"
    if path.exists():
        raise SystemExit(f"기존 측정 파일을 먼저 별도 보관하세요. {path}")
    if not Path(PERF).exists():
        subprocess.run(["nix-store", "--realise", PERF], check=True)
    os.environ["LC_ALL"] = "C"
    policy = Path("/sys/devices/system/cpu/cpu0/cpufreq")
    run = dict(date=datetime.now().astimezone().isoformat(timespec="seconds"),
               kernel=version, system=Path("/run/booted-system").resolve().name,
               governor=(policy / "scaling_governor").read_text().strip(),
               epp=(policy / "energy_performance_preference").read_text().strip(),
               load_before=os.getloadavg(), perf=PERF, tests=TESTS,
               samples={name: [] for name in TESTS})
    if run["governor"] != "performance" or run["epp"] != "performance":
        raise SystemExit("CPU0 governor와 EPP를 performance로 맞춰 주세요.")
    for i in range(10):
        print("warmup" if not i else f"{i}/9", flush=True)
        for name in TESTS:
            value = measure(name)
            if i:
                run["samples"][name].append(value)
    run["load_after"] = os.getloadavg()
    with path.open("x") as file:
        json.dump(run, file, indent=2)
        file.write("\n")
    report()
