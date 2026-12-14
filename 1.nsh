@echo -off
cls
set FilePath EFI
set BiosFile H76MD422_133_bios.bin
set FullFile H76MD422_133_full.bin
set DoneFlag FLASH_DONE.TXT
set ResFile FLASH_RESULT.TXT
set BkName bios_backup.bin

echo ==============================================================
echo   OPTION 1 : FLASH   microcode 0x104  to  0x133
echo ==============================================================
#
for %a run (0 20)
    fs%a:
    cd \
    cd %FilePath%
    if exist %BiosFile% then
        goto found
    endif
endfor
echo [ERROR] cannot find %FilePath%\%BiosFile% on fs0..fs20
echo         copy the EFI folder to the ROOT of the stick.
goto end

:found
echo [OK] package found, current path is:
pwd
if exist %DoneFlag% then
    echo [NOTE] this stick already flashed once before. FLASH_DONE.TXT exists.
    echo        flashing again anyway, because you asked for option 1.
endif
#
echo Start in 5 seconds. Do not touch the machine.
stall 5000000
#
echo [1/4] backup current BIOS region  to  %BkName%
FPT -bios -d %BkName%
#
echo [2/4] write BIOS region  ( 12648448 bytes, be patient )
FPT -bios -f %BiosFile%
set RC %lasterror%
#
echo [3/4] read back  to  bios_after.bin
FPT -bios -d bios_after.bin
#
if %RC% == 0 then
    goto done
endif
goto failed

:done
echo done > %DoneFlag%
echo FLASH OK > %ResFile%
echo package : %BiosFile% >> %ResFile%
echo step2   : FPT -bios -f returned 0 >> %ResFile%
echo next    : microcode switch OFF, VMD ON >> %ResFile%
echo [4/4] FLASH OK. Rebooting in 5 seconds. Pull the stick out now.
stall 5000000
reset -c
reset
goto end

:failed
echo FLASH FAILED > %ResFile%
echo package : %BiosFile% >> %ResFile%
echo step2   : FPT -bios -f returned %RC% >> %ResFile%
echo [4/4] FLASH FAILED  rc=%RC%
echo       machine is NOT bricked, nothing was half written on purpose.
echo       retry option 1, or try the vendor way :  FPT -f %FullFile%
goto end

:end
#
echo Back to UEFI Shell. Type  reset  to reboot, or  2  to restore.
