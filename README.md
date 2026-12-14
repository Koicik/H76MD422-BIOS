# 华南金牌 H76MD422（B760M-D4 V2.0）BIOS 微码更新包

**中文** ｜ [English](README.en.md)　·　整包下载：[Releases](../../releases)　·　姊妹仓库：[0x137 版](https://github.com/Koicik/H76MD422-BIOS-137)

把这块主板的 BIOS 实际加载的 CPU 微码从 **0x104** 换成 **0x133**，并附带一支开箱即用的 UEFI 刷写 U 盘套件和原状态回滚镜像。

> 适用主板：华南金牌 B760M-D4 V2.0（固件代号 H76MD422），基于厂商 2025-09-18 发布的 "更新 12F / PCIE 4.0" 版本改造。
> 验证平台：i5-14600KF + B760M-D4 + 2×16GB DDR4，已实机刷入并正常启动。
>
> 姊妹仓库：微码 **0x137**（Intel 最新，需搬移微码块，**未实机验证**）→ <https://github.com/Koicik/H76MD422-BIOS-137>

## 为什么会有这个包

厂商那版 BIOS 的文件名写着"更新 12F"，但机器里实际跑的仍是 **0x104**。

原因是镜像里有**两份**微码 FFS 文件：

| FFS 文件 | 位置 | CPUID 06-B7-01 版本 |
| --- | --- | --- |
| `17088572-377F-44EF-8F4E-B09FFF46A070` | 0x8303E8 | 0x104 |
| `8C9D155D-741B-4602-8EE1-E8086457EE5F` | 0xA1A718 | 0x12F |

FIT 表（0xA1A580）里 10 条微码项**全部指向第一份**，第二份从来没被引用过 —— 所以 0x12F 只是躺在镜像里占地方，CPU 永远加载不到。

微码版本谱系（CPUID 0xB0671，取自 Intel 官方 `Intel-Linux-Processor-Microcode-Data-Files`）：

| 版本 | 日期 | 大小 |
| --- | --- | --- |
| 0x104 | 2022-04-19 | 197,632 B |
| 0x12F | 2025-03-17 | 219,136 B |
| 0x133 | 2025-10-08 | 219,136 B |
| 0x137 | 2026-02-18 | 246,784 B |

**本包做的是 0x133**，原因很实在：0xB33B30 那个槽位固定 219,136 字节，0x133 正好同长度，**原位替换，整片镜像一个字节都不位移**。而 0x137 是 246,784 字节，比槽位多 27,648 字节，整片镜像里最大的连续空白区只有 224,424 字节（0xC09340–0xC3FFE8），装不下；硬上只能重排模块，出错就是不可启动。所以 0x137 不在本包里。

改动只涉及两处、共 217,739 字节（微码整块 + FIT 第 7 项地址/校验字节），FV 头、Block Map、FFS 文件表、描述符、ME 区、0xC80000 以后区域全部与原版逐字节一致。细节见 [docs/tech-details.md](docs/tech-details.md)。

## 包内容

```
flash-kit/                     ← 整个目录拷到 FAT32 U 盘根目录即可用
  startup.nsh                  开机菜单（不按键什么都不做）
  1.nsh      → 刷写 0x133
  2.nsh      → 回滚到原状态
  EFI/
    Fpt.efi                    Intel Flash Programming Tool
    fparts.txt
    H76MD422_133_bios.bin      12,648,448 B  BIOS 区镜像（刷的就是这个）
    H76MD422_133_full.bin      16,777,216 B  整片镜像（-bios 尺寸不匹配时的后备方案）
    ROLLBACK_bios.bin          12,648,448 B  改造前的原状态 BIOS 区
    BOOT/bootx64.efi, bootia32.efi
docs/
  tech-details.md              字节级改动说明
  flash-guide.md               刷写与回滚的详细步骤
```

两个镜像文件的区别（**别刷错**）：

- `H76MD422_133_bios.bin`（12,648,448 B = 0xC10000）只含 BIOS 区。`FPT -bios -f` 要求文件大小等于区域大小，所以必须用这一份。
- `H76MD422_133_full.bin`（16,777,216 B）是整片镜像，含 Flash Descriptor + ME。喂给 `-bios -f` 会被拒绝（`file size does not match region size`），只能走 `FPT -f` 整片写。

BIOS 区边界是从 Flash Descriptor 的 FLREG1 读出来的，起点不是 0x800000，而是 **0x3F0000**，长度 0xC10000：

| 区域 | 范围 | 大小 |
| --- | --- | --- |
| Descriptor | 0x000000–0x000FFF | 4 KB |
| ME | 0x001000–0x3DAFFF | 约 3.8 MB |
| BIOS | 0x3F0000–0xFFFFFF | 12,648,448 B |

## 刷写步骤

1. **先关安全启动**。套件里的 `bootx64.efi` / `bootia32.efi` / `Fpt.efi` 都没有数字签名（PE 证书表长度 = 0），安全启动开着会直接拒绝加载；这块板的 BIOS 里也没有内置 EFI Shell 可以退，只能先关。刷完再开回来。
2. 把 `flash-kit/` 里的内容拷到 **FAT32** U 盘根目录，UEFI 方式启动。
3. 出现菜单后，**不按键它什么都不会执行**，手动敲命令再回车：
   - 输 `1.nsh` 回车 = 刷写
   - 输 `2.nsh` 回车 = 回滚
4. 两个脚本内部都是同样四步：
   1. `FPT -bios -d bios_backup.bin` — 先备份当前 BIOS 区
   2. `FPT -bios -f <镜像>` — 写入
   3. `FPT -bios -d bios_after.bin` — 读回留档
   4. 成功写 `FLASH_RESULT.TXT` 并 5 秒后自动重启；失败写 `FAILED` 并停在 Shell 不重启

   看到 `FPT Operation Passed` 即成功；备份与读回都应该是 12,648,448 字节。若第 2 步报尺寸不匹配，改用厂商同款命令 `FPT -f H76MD422_133_full.bin`。
5. **断一次电重启**，进 BIOS 把下面三项改回来。

## 刷完必做：三项设置复位

`FPT -bios` 是整区写，而 BIOS 区第一个字节（0x3F0000）就是 NVAR 变量存储，所以**所有 BIOS 设置会回到镜像里的出厂默认**。必须手动改回：

| 项目 | 改成 | 不改的后果 |
| --- | --- | --- |
| 微码开关（显示 104 的那一项） | **Disabled** | 开着一律卡 POST，进不去 BIOS |
| VMD | **Enabled** | 进系统蓝屏 0x7B，找不到启动盘 |
| 安全启动 | 按需（一般 Enabled 用回） | — |
| 启动顺序 | 按需 | 可能从错误设备启动 |

## 验证微码是否真的换了

进 Windows 后执行：

```
reg query "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" /v "Update Revision"
```

应为 `33 01 00 00`（= 0x133）。刷之前一般是 `04 01 00 00`（= 0x104）。

## 回滚

- 最省事：插同一支 U 盘、开机、输 `2.nsh`，会把 `ROLLBACK_bios.bin` 写回去。
- 也可以在 Shell 里 `FPT -bios -f bios_backup.bin`（前提是刷写前那份备份还在）。
- 已经进不去 Shell：把厂商原版 `H76MD422.bin` 切出 BIOS 区（从 0x3F0000 起取 0xC10000 字节），再用 `-bios -f` 刷回。

回滚到 0x104 之后，**微码开关必须重新设为 Enabled**，否则加载的还是镜像里那份。

## 校验值

| 文件 | 大小 (B) | SHA256 |
| --- | --- | --- |
| `flash-kit/EFI/H76MD422_133_bios.bin` | 12,648,448 | `E8D23F63CA0B2ABE3CC09996115419B30A12DB503AB374C978498B0A0E025504` |
| `flash-kit/EFI/H76MD422_133_full.bin` | 16,777,216 | `ABEB828A71CF992D2E1D78D9A81515EEECFD7C4846714977ED90D5767A25159B` |
| `flash-kit/EFI/ROLLBACK_bios.bin` | 12,648,448 | `C11B5AD1A8693CEFBFFA42B9D11C5B1DAC4B91879007724A53D2388FA4DE9401` |
| `flash-kit/EFI/Fpt.efi` | 1,906,144 | `A31FADFD71EFD69F9220E12DD5D31C6A7606BC4B14EC57E87F4A7CC85D7D9297` |

MD5：`H76MD422_133_bios.bin` = `c419fb2c4c4c4b0a247398108263ce01`，`H76MD422_133_full.bin` = `8e920aa7cc010a56fcce8fa9cc122b95`。

## 代价与风险

- 0x12F / 0x133 / 0x137 都带 Intel 的 UVP / CEP 强制。**如果你是为了解锁降压才留在 0x104，那就别刷**。真刷了也能降压，但要额外关掉 `UnderVolt Protection`、`IA CEP`，并降 `IA AC Loadline`。
- 刷写途中断电 = 大概率变砖，务必保证供电稳定，别用笔记本电池或者插排上乱跳的电源。
- 本改动只影响微码加载，不破坏 Secure Boot 体系，也不动 ME。
- 0x137 不在包内（槽位装不下），0x12F 变体也未包含。

## 免责声明

这是基于**华南金牌官方发布的 BIOS**改出来的镜像，版权归原厂所有；此处分发仅面向持有该型号主板的用户，用于自行维修/升级。刷 BIOS 属于高风险操作，**后果自负**。如果原厂认为本仓库侵犯其权益，请提 issue，会立即下架。
