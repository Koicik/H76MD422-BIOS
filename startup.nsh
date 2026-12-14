@echo -off
cls
echo ==============================================================
echo    HUANANZHI B760M-D4   BIOS / MICROCODE TOOL
echo    BIOS region only : 0x104  versus  0x133
echo ==============================================================
#
echo    [1]  FLASH    0x104  to  0x133   (newest microcode)
echo    [2]  RESTORE  back to the original 0x104 image
#
echo   ------------------------------------------------------------
echo    Type   1.nsh  then press Enter  =  FLASH
echo    Type   2.nsh  then press Enter  =  RESTORE
echo    ( this shell does NOT add .nsh : type the full name )
echo   ------------------------------------------------------------
#
echo    Nothing runs by itself. Pick one and wait until it finishes.
echo    Never cut power while bytes are being written.
#
echo    Both choices rewrite the whole 12,648,448 byte BIOS region
echo    and therefore reset every BIOS setup value. Afterwards go
echo    into BIOS and set:  microcode switch = DISABLED , VMD = Enabled
echo ==============================================================
#
