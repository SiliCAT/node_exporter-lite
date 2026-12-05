# T01.ARMv5 — 工具链准入与 SandPlug 实机验收基线

日期：2026-12-05。配方：`minimal`。参考平台：SandPlug（Pogoplug / Marvell Kirkwood）。
本记录保存实际证据，不宣称所有 ARMv5 设备或未来配方均已通过验收。

## 1. 构建与实验来源

| 项目 | 基线 |
| --- | --- |
| 已通过 amd64/arm64 T01 的提交 | [517868e](https://github.com/SiliCAT/node_exporter-lite/commit/517868eee8af5b859bde10f7e7bc97ee9bb33b82) |
| ARMv5 实机测试二进制来源 | [365f632](https://github.com/SiliCAT/node_exporter-lite/commit/365f632b6d154fbb89e2c25fe4eb97095869af29) |
| 第三轮诊断构建 | [47490891843](https://github.com/SiliCAT/node_exporter-lite/actions/runs/47490891843) |
| 诊断 Artifact | [15920113458](https://github.com/SiliCAT/node_exporter-lite/actions/runs/47490891843/artifacts/15920113458)（临时产物） |
| Artifact ZIP SHA256 | `5efc024a37fd7fa4215af0129c234f50f01108d0fc3b5ae99c13af345fd888d9` |
| node_exporter SHA256 | `e6fc4833abb762fffcbd6bbbb27321e10abbcbe5a5b123d2bf98310f50d2f3a8` |
| ARMv5 二进制 | 322508 B（约 315 KiB） |
| Nim | 2.2.14，ARC，release，LTO |
| Bootlin 工具链 | armv5-eabi--musl--stable-2025.08-1.tar.xz |
| 工具链 SHA256 | `8cdb4ad70c6b5a66427fa3315fe3ddde1c19c90232674dec59045e04d2a36cf1` |
| GCC / musl | 14.3.0 / 1.2.5 |
| GCC target | arm-buildroot-linux-musleabi |
| 目标参数 | `-march=armv5te -marm -mfloat-abi=soft` |

工具链来源：[Bootlin ARMv5 EABI](https://toolchains.bootlin.com/releases_armv5-eabi.html)。
Artifact 有保留期限；Git 提交、哈希及本文件为长期追溯依据。

## 2. 失败与诊断结论

1. [47490186387](https://github.com/SiliCAT/node_exporter-lite/actions/runs/47490186387)：工具链下载、校验及启动成功；Nim 实际调用宿主 GCC，未完成 C 编译。
2. [47490514173](https://github.com/SiliCAT/node_exporter-lite/actions/runs/47490514173)：明确 GCC 与链接器配置后，ARMv5 编译及链接成功。严格 ELF 属性检查因 v5TEJ / Thumb-2 拒绝。
3. [47490891843](https://github.com/SiliCAT/node_exporter-lite/actions/runs/47490891843)：保留严格检查并输出链接映射和完整对象属性。ELF32、Little Endian、ARM、EABI5、Soft-float、无 INTERP、无 DT_NEEDED 均已确认；最终组合属性仍被当时规则拒绝。由此产生本次实机候选。

实际 `readelf -A` 结果：

```text
Tag_CPU_name: "5TEJ"
Tag_CPU_arch: v5TEJ
Tag_ARM_ISA_use: Yes
Tag_THUMB_ISA_use: Thumb-2
```

诊断归档中，43 个 Nim 生成对象均为 v5TE / Thumb-1；已检查的 CRT、libgcc 等常规对象为 v5TEJ / Thumb-1。
在已检查归档成员中，`libc.a(atomics.lo)` 是唯一 Thumb-2 标记来源，其 CPU 属性为 v4T，且链接映射确认它进入了最终程序。归档成员统计不等于实际链接成员统计。

musl 1.2.5 的 [atomics.s](https://github.com/ifduyue/musl/blob/v1.2.5/src/thread/arm/atomics.s) 包含多架构原子操作实现，并明确以低 ISA 属性标记该文件；[__set_thread_area.c](https://github.com/ifduyue/musl/blob/v1.2.5/src/thread/arm/__set_thread_area.c) 根据 HWCAP 等信息选择执行路径。旧 ARM 使用内核 kuser helpers。较高版本指令存在于二进制，不等于必然在 ARMv5 上执行。SandPlug 实机验证提供了独立的运行证据；未读取到 HWCAP / 内核 CONFIG_KUSER_HELPERS 的独立实测输出，不将其写为已测结论。

## 3. 实机平台

用户在 SandPlug 上执行 `uname -m`、`uname -r`、`cat /proc/cpuinfo`：

```text
armv5tel
7.1.9-kirkwood-tld-1
processor       : 0
model name      : Feroceon 88FR131 rev 1 (v5l)
BogoMIPS        : 333.33
Features        : swp half thumb fastmult edsp
CPU implementer : 0x56
CPU architecture: 5TE
CPU variant     : 0x2
CPU part        : 0x131
CPU revision    : 1
Hardware        : Marvell Kirkwood (Flattened Device Tree)
```

ARMv5TE、32 位、Little Endian；Features 未报告 VFP。测试以普通用户执行，未注册持久化服务，监听回环地址 127.0.0.1:19100。

## 4. 实机验收记录

### 4.1 启动

`sha256sum node_exporter` 与上方候选哈希完全一致。
文件权限为 `-rwxr-xr-x`，`ls -lh` 显示 315K。

```sh
ulimit -c 0
timeout 10s ./node_exporter --help
echo "RC=$?"
```

```text
Node Exporter Lite — minimal
Usage: node_exporter [options]
  --web.listen-address=<address>:<port>  (default: 0.0.0.0:9100)
  --collector.textfile.directory=<path>  (default: disabled)
  --help
RC=0
```

### 4.2 HTTP 与 VERSION

进程参数：`./node_exporter --web.listen-address=127.0.0.1:19100`。

```sh
curl --max-time 5 -fsS http://127.0.0.1:19100/health
curl --max-time 5 -fsS http://127.0.0.1:19100/metrics
curl --max-time 5 -fsS http://127.0.0.1:19100/
```

```text
OK

# HELP node_exporter_build_info A metric with a constant '1' value labeled by version and nimversion
# TYPE node_exporter_build_info gauge
node_exporter_build_info{version="0.1.0-dev",nimversion="2.2.14"} 1
<!doctype html><html><head><title>Node Exporter Lite</title></head><body><h1>Node Exporter Lite</h1><a href='/health'>Health</a> <a href='/metrics'>Metrics</a></body></html>
```

三个请求成功；VERSION 已实际运行，TEXTFILE 已编入但未启用。不能据此宣称 T02、T03 或 T04 的全部边界用例通过。

### 4.3 连续采集

```sh
time (
    for i in $(seq 1 100); do
        curl --max-time 5 -fsS http://127.0.0.1:19100/metrics >/dev/null ||
            exit 1
    done
)
echo "RC=$?"
```

```text
real    0m29.512s
user    0m10.894s
sys     0m7.616s
RC=0
```

100/100 次成功；平均每轮 295.12 ms（含独立 curl 进程、shell、TCP 建连等客户端成本，不是 exporter 的单请求服务耗时）。

## 5. Minimal Recipe 资源占用基线

来源：同一进程 PID 8129 的 `ps`、`/proc/PID/status`；采集前另有 `smaps_rollup`。Linux 输出标注 kB，以下按 KiB 记录。

| 指标 | HTTP 三次访问后、连续采集前 | 连续 100 次采集后 | 增量 |
| --- | ---: | ---: | ---: |
| VmPeak | 1004 | 1004 | 0 |
| VmSize / VSZ | 1000 | 1000 | 0 |
| VmHWM | 476 | 480 | +4 |
| VmRSS / RSS | 476 | 480 | +4 |
| RssAnon | 160 | 164 | +4 |
| RssFile | 316 | 316 | 0 |
| VmData | 548 | 548 | 0 |
| VmStk | 132 | 132 | 0 |
| VmSwap | 0 | 0 | 0 |
| Threads / NLWP（个） | 1 | 1 | 0 |
| ps %CPU（%） | 0.0 | 0.2 | +0.2 |

采集前 `smaps_rollup`：

```text
Rss:                 476 kB
Pss:                 472 kB
Private_Clean:       308 kB
Private_Dirty:       160 kB
Swap:                  0 kB
```

采集后没有采集 smaps_rollup，不补写推测值。RSS 增量 4 KiB，虚拟内存大小及数据区域未扩大；短期测试未发现明显增长，但不是长期无泄漏证明。ps %CPU 为进程生命周期平均值，不是单次 scrape 的 CPU 成本。未与官方 Node Exporter 在同设备、同 Collector、同负载下进行对照，不能声称固定倍数优势。

**参考基线：315 KiB 静态二进制，480 KiB RSS（100 次 scrape 后），单线程、无 swap。** 后续 Collector 的资源边际成本应在同平台、相同配置和测量方法下比较。SandPlug 作为资源受限参考平台；32 位 Collector 的容量、累计流量等计算应明确使用适当的 64 位整数。

## 6. 正式静态准入规则（收尾修订）

- 保持 ELF32 / ARM / Little Endian / EABI5 / Soft-float / 无 INTERP / 无 DT_NEEDED，不允许硬件浮点或 SIMD 属性。
- 只允许固定哈希的 Bootlin stable-2025.08-1；升级工具链必须重新研究和实机验证。
- 本次生成的每个 Nim 对象必须是 v5TE，不能具有 Thumb-2 或硬件浮点属性。
- 链接映射中的输入限定为已审查的工具链 CRT/静态库、本次对象、LTO 临时对象及链接器 stubs；新增未知链接输入必须重新审核。
- 最终 v5TEJ / Thumb-2 组合仅在上述条件、且已审查的 libc.a(atomics.lo) 属性和实际链接关系一致时准入；不修改 ELF 属性，不关闭检查。
- `armv5-admission.log` 保存工具链身份、对象检查、链接输入审核与产物 SHA256，最终验收核对证明与二进制。异常时保留标明 REJECTED 的诊断产物，不冒充正式 Artifact。
- 正常构建仅保留简短证明，完整链接图和属性日志按需通过 `ARMV5_DIAGNOSTICS=1` 启用，或在来源审核失败时自动保存。当前默认分支未启用新版手动触发接口时，可使用本地 Podman build 参数。
- 本规则仅针对已审核的工具链与当前 Minimal Recipe；静态属性审核并非整程序指令级证明，也不能替代设备运行测试。新增 Collector、链接库、工具链或目标平台时重新评估。

本地诊断构建（在 amd64 宿主执行）：

```sh
podman build --platform linux/amd64 --target binary \
    --build-arg RECIPE=minimal --build-arg TARGET_ARCH=armv5 \
    --build-arg ARMV5_DIAGNOSTICS=1 -o dist/minimal-armv5 .
sh recipes/minimal/check.sh dist/minimal-armv5/node_exporter armv5
```

## 7. 状态边界

已完成：交叉构建、原始候选的静态结构检查、属性异常溯源、SandPlug 启动、回环 HTTP、VERSION、100 次连续 scrape、初步资源基线。

本次收尾提交后的三架构回归构建尚需确认。新 ARMv5 Artifact 应首先比对实机测试哈希；不同哈希须重新实机验证。未完成：TEXTFILE 实际采集及错误边界、默认/其他监听完整验收、指标格式校验、SIGINT/SIGTERM 及端口释放、长时间资源稳定性、完整构建期裁剪验证。T02–T07 不因本专项自动关闭。不发布正式 Release。
