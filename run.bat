@echo off
rem Build the project, then run the tests. Exit code 0 = all tests passed.
cd /d "%~dp0"

gcc -x assembler grades.asm test_grades.asm -o test_grades.exe
if errorlevel 1 (
    echo BUILD FAILED
    exit /b 1
)

.\test_grades.exe
exit /b %errorlevel%
