@echo -off
cls
set FilePath EFI
set RollFile ROLLBACK_bios.bin
set BkName backup_before_restore.bin
set ResFile RESTORE_RESULT.TXT

echo ==============================================================
echo   OPTION 2 : RESTORE the original 0x104 BIOS image
echo ==============================================================
#
for %a run (0 20)
    fs%a:
    cd \
    cd %FilePath%
    if exist %RollFile% then
        goto found
    endif
endfor
echo [ERROR] cannot find %FilePath%\%RollFile% on fs0..fs20
goto end

:found
echo [OK] rollback image found, current path is:
pwd
#
echo This writes the BIOS region you had BEFORE any microcode mod.
echo Start in 5 seconds. Do not touch the machine.
stall 5000000
#
echo [1/4] backup current BIOS region  to  %BkName%
FPT -bios -d %BkName%
#
echo [2/4] write rollback image  ( 12648448 bytes, be patient )
FPT -bios -f %RollFile%
set RC %lasterror%
#
echo [3/4] read back  to  bios_after_restore.bin
FPT -bios -d bios_after_restore.bin
#
if %RC% == 0 then
    goto done
endif
goto failed

:done
echo RESTORE OK > %ResFile%
echo package : %RollFile% >> %ResFile%
echo step2   : FPT -bios -f returned 0 >> %ResFile%
echo [4/4] RESTORE OK. Rebooting in 5 seconds.
echo       You are back on 0x104, so the microcode switch MUST be Enabled.
echo       Delete FLASH_DONE.TXT on the stick if you want to flash again.
stall 5000000
reset -c
reset
goto end

:failed
echo RESTORE FAILED > %ResFile%
echo package : %RollFile% >> %ResFile%
echo step2   : FPT -bios -f returned %RC% >> %ResFile%
echo [4/4] RESTORE FAILED  rc=%RC%  - retry option 2.
goto end

:end
#
echo Back to UEFI Shell. Type  reset  to reboot.
