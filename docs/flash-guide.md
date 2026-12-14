# 刷写与回滚详细步骤

## 0. 准备

- 一支 **FAT32** U 盘（不需要做启动盘，普通数据盘即可）
- 稳定的市电供电，刷写过程中**绝对不能断电**
- 最好先把当前 BIOS 用厂商自带方式导出/截图一遍，记下 VMD、启动顺序、安全启动的状态

## 1. 关安全启动

进 BIOS → 安全启动（Secure Boot）→ **Disabled**。

原因：套件里的 `bootx64.efi` / `bootia32.efi` / `Fpt.efi` 都没有数字签名（PE 证书表长度 = 0），安全启动开着会直接拒绝加载；这块板的 BIOS 没有内置 EFI Shell 可以退。

## 2. 拷 U 盘

把 `flash-kit/` **里面的内容**（不是这个目录本身）拷到 U 盘根目录，结构应该是：

```
U盘根\
  startup.nsh
  1.nsh
  2.nsh
  EFI\
    Fpt.efi
    fparts.txt
    H76MD422_133_bios.bin
    H76MD422_133_full.bin
    ROLLBACK_bios.bin
    BOOT\
      bootx64.efi
      bootia32.efi
```

## 3. 从 U 盘 UEFI 启动

开机按启动菜单键，选 U 盘的 **UEFI** 项（不是 Legacy）。

`startup.nsh` 会打印菜单，但**它自己什么都不做**——必须手动敲命令：

| 操作 | 效果 |
| --- | --- |
| 输 `1.nsh` 回车 | 把 BIOS 区刷成 0x133 |
| 输 `2.nsh` 回车 | 把 BIOS 区写回改造前的原状态 |

注意这个 Shell **不会自动补 `.nsh` 后缀**，要输完整文件名。

## 4. 刷写过程中的四步

`1.nsh` 的执行顺序：

1. `FPT -bios -d bios_backup.bin` — 备份当前 BIOS 区
2. `FPT -bios -f H76MD422_133_bios.bin` — 写入（12,648,448 字节，耐心等）
3. `FPT -bios -d bios_after.bin` — 读回留档
4. 成功写 `FLASH_RESULT.TXT`，5 秒后自动重启；失败写 `FAILED` 并停住不重启

判据：出现 `FPT Operation Passed`，备份与读回文件都应为 12,648,448 字节。

**第 2 步报尺寸不匹配怎么办**：改用整片写 `FPT -f H76MD422_133_full.bin`（厂商自己发的包就是这么刷的，会连 ME 和描述符一起写）。

## 5. 刷完进 BIOS 改三项

`FPT -bios` 是整区写，而 BIOS 区首字节（0x3F0000）就是 NVAR 变量存储，所以设置全部回默认。必须改回：

| 项目 | 值 | 不改的后果 |
| --- | --- | --- |
| 微码开关 | **Disabled** | 卡 POST，进不去 BIOS |
| VMD | **Enabled** | 进系统蓝屏 0x7B |
| 安全启动 | 按需 | — |
| 启动顺序 | 按需 | — |

## 6. 验证

Windows 命令提示符：

```
reg query "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" /v "Update Revision"
```

返回 `33 01 00 00` 即成功（0x133）。原值是 `04 01 00 00`（0x104）。

## 7. 回滚

- U 盘仍在手上：开机 → 输 `2.nsh` → 自动写回 `ROLLBACK_bios.bin`。
- Shell 里手动：`FPT -bios -f bios_backup.bin`（用第 4 步第 1 小步生成的那份）。
- 已经进不去 Shell：用厂商原版 `H76MD422.bin` 从 `0x3F0000` 切出 12,648,448 字节，`FPT -bios -f` 刷回。
- 回滚后**微码开关要重新设为 Enabled**。U 盘上的 `FLASH_DONE.TXT` 可以删掉，方便再次刷写。

## 常见现象对照

| 现象 | 大概率原因 |
| --- | --- |
| 开机卡在自检、黑屏进不去 BIOS | 微码开关被打开了 → 断电重进，改 Disabled |
| 进系统蓝屏 0x7B | VMD 被复位成 Disabled → 改成 Enabled |
| U 盘启动后直接进 Shell、没有菜单 | `startup.nsh` 不在根目录，或不是 UEFI 方式启动 |
| `FPT -bios -f` 报尺寸不匹配 | 用了 16MB 的 `_full.bin`，改 `FPT -f` |
| 提示拒绝加载 efi | 安全启动没关 |
