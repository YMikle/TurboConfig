param(
    [int]$DurationSeconds = 4, # Длина анимации
    [int]$FPS = 27, # Кадры в секунду
    [int]$LogoWidth = 100, # Ширина логотипа в символах (не пикселях)
    [int]$LogoHeight = 50, # Высота логотипа в символах (не пикселях)
    [bool]$Use720p = $true # По умолчанию пробуем увеличить окно
)

# примечание: Если указываешь больше 28 кадров, то секунды перестают быть секундами и начинают быть "условными единицами времени", которые зависят от производительности компьютера.

# 1. Импорт модуля
Import-Module "$PSScriptRoot\TurboLogo.psm1" -Force

# 2. Запуск анимации
# Если окно слишком маленькое и ForceResize не поможет (например, в CI/CD),
# функция Show-LogoAnimation просто сделает return, и скрипт пойдет дальше.
Show-LogoAnimation -DurationSeconds $DurationSeconds -FPS $FPS -Width $LogoWidth -Height $LogoHeight -ForceResize:$Use720p

# 3. Основной функционал скрипта (Брендинг не влияет на работу)
Write-Host "Start main config scenario..." -ForegroundColor Cyan

# Имитация полезной нагрузки
Start-Sleep -Seconds 1
Write-Host "[OK] Checking the environment" -ForegroundColor Green
Start-Sleep -Seconds 1
Write-Host "[OK] Loading the configuration" -ForegroundColor Green
Start-Sleep -Seconds 1
Write-Host "The script has successfully completed its work." -ForegroundColor Green