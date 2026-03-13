<#
.SYNOPSIS
    Модуль для генерации и анимации ASCII-логотипа.
.DESCRIPTION
    Данный модуль выполняет математический рендеринг логотипа в ASCII-графике,
    управляет размерами и стилями окна консоли Windows (Win32 API), 
    а также воспроизводит плавную покадровую анимацию без мерцания.
#>

# ============================================================================
# 1. ИНИЦИАЛИЗАЦИЯ WIN32 API (Выполняется один раз при импорте модуля)
# ============================================================================
# Проверяем, не был ли уже скомпилирован класс ConsoleWin в текущей сессии PowerShell.
# Если попытаться скомпилировать его дважды, PowerShell выдаст неустранимую ошибку.
if (-not ("ConsoleWin" -as [type])) {
    # C#-код, который импортирует нативные функции Windows (user32.dll и kernel32.dll)
    $kernel = @"
    using System;
    using System.Runtime.InteropServices;

    public static class ConsoleWin {
        // Получает уникальный идентификатор (handle/hWnd) текущего окна консоли
        [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
        
        // Получает координаты углов окна (Left, Top, Right, Bottom) относительно экрана
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
        
        // Универсальная функция для изменения размера, позиции и Z-индекса окна
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
        
        // Читает системные атрибуты окна (например, наличие рамок, кнопок управления)
        [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr hWnd, int nIndex);
        
        // Записывает новые системные атрибуты окна (используется для блокировки ресайза)
        [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

        // Структура для хранения координат окна, необходима для функции GetWindowRect
        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
    }
"@
    # Компилируем C#-код и добавляем его в текущую сессию PowerShell
    Add-Type -TypeDefinition $kernel -PassThru | Out-Null
    
    # Подключаем библиотеку Windows Forms для получения разрешения экрана (нужно для центрирования)
    Add-Type -AssemblyName System.Windows.Forms | Out-Null
}

# ============================================================================
# 2. МАТЕМАТИЧЕСКАЯ МОДЕЛЬ И РЕНДЕР ЛОГОТИПА
# ============================================================================
function Get-LogoAscii {
    param(
        [int]$Width = 80,           # Ширина холста в символах
        [int]$Height = 80,          # Высота холста в символах
        [double]$m = 1.0,           # Базовый масштаб математической модели
        [double]$Angle = 0.0,       # Угол поворота лопаток (в радианах)
        [double]$X_offset = 0.0,    # Смещение логотипа по оси X
        [double]$Y_offset = 0.0,    # Смещение логотипа по оси Y
        [double]$FontRatio = 2.1    # Компенсация пропорций шрифта консоли (символы обычно в 2 раза выше своей ширины)
    )

    # --- Константы (строго по ТЗ, без сокращений) ---
    # K_Turbo содержит дату основания компании-партнера (27.08.2010)
    $K_Turbo = 27 / (8 * (2+0+1+0))
    
    # Вычисление толщины элементов на основе коэффициента
    $Thickness = $m * (3*$K_Turbo - 3)

    # Предварительные вычисления радиусов для лопаток (Теорема Пифагора)
    $R2 = [Math]::Pow(4.4*$m, 2) + [Math]::Pow(1.1*$m, 2)
    $R  = [Math]::Sqrt($R2)
    
    # Границы изгиба лопаток (внутренняя и внешняя дуга)
    $QBladeBendMin = [Math]::Pow($R - $Thickness/2, 2)
    $QBladeBendMax = [Math]::Pow($R + $Thickness/2, 2)

    # Квадраты радиусов для различных элементов логотипа (для ускорения вычислений в цикле)
    $m2 = [Math]::Pow($m, 2)                                # Внутренний радиус кольца
    $holeR2 = [Math]::Pow(1.75*$m, 2)                       # Радиус центрального отверстия
    $ringMaxR2 = [Math]::Pow($m + $Thickness, 2)            # Внешний радиус кольца
    $ellipseX_den = [Math]::Pow(3*$m*$K_Turbo, 2)           # Знаменатель эллипса по оси X
    $ellipseY_den = [Math]::Pow(3*$m, 2)                    # Знаменатель эллипса по оси Y

    # Координаты центра холста
    $cx = $Width / 2.0
    $cy = $Height / 2.0

    # --- ДИНАМИЧЕСКИЙ МАСШТАБ ---
    # Вычисляем максимальный физический размер логотипа (по ширине внешнего эллипса)
    $MaxMathRadius = 3.0 * $m * $K_Turbo
    # Добавляем 15% отступа (padding), чтобы логотип не касался краев консоли
    $ViewBox = $MaxMathRadius * 1.15 

    # Рассчитываем, какой масштаб нужен, чтобы вписать ViewBox в заданные Width и Height
    $ScaleY_calc = $cy / $ViewBox
    $ScaleX_calc = $cx / ($ViewBox * $FontRatio)
    
    # Выбираем минимальный масштаб, чтобы логотип гарантированно влез целиком
    $BaseScale = [Math]::Min($ScaleX_calc, $ScaleY_calc)
    
    # Применяем компенсацию шрифта к оси X (сплющиваем математику, чтобы на экране выглядело ровно)
    $ScaleX = $BaseScale * $FontRatio
    $ScaleY = $BaseScale

    # --- ГЕНЕРАЦИЯ ЛОПАТОК ---
    $n = 12 # Количество лопаток
    $step = 2 * [Math]::PI / $n # Шаг угла между лопатками (в радианах)

    $blades = @()
    # Создаем базовые (неповернутые) лопатки
    for ($k = 0; $k -lt $n; $k++) {
        $phi = $k * $step
        $blades += @{
            Xc = 4.4*$m*[Math]::Cos($phi) - 1.1*$m*[Math]::Sin($phi) # Центр лопатки X
            Yc = 4.4*$m*[Math]::Sin($phi) + 1.1*$m*[Math]::Cos($phi) # Центр лопатки Y
            SinPhi = [Math]::Sin($phi) # Предрасчет синуса для нормали
            CosPhi = [Math]::Cos($phi) # Предрасчет косинуса для нормали
        }
    }

    # Предрасчет тригонометрии для текущего кадра анимации (угла поворота)
    $sinAngle = [Math]::Sin($Angle)
    $cosAngle = [Math]::Cos($Angle)

    $rotatedBlades = @()
    # Применяем матрицу поворота к каждой лопатке
    foreach ($blade in $blades) {
        $rotatedBlades += @{
            # Новые координаты центра лопатки после поворота
            Xc = $blade.Xc * $cosAngle - $blade.Yc * $sinAngle
            Yc = $blade.Xc * $sinAngle + $blade.Yc * $cosAngle
            # Поворот вектора нормали (определяет, с какой стороны от центра рисуется лопатка)
            NormalX = (-$blade.SinPhi) * $cosAngle - ($blade.CosPhi) * $sinAngle
            NormalY = (-$blade.SinPhi) * $sinAngle + ($blade.CosPhi) * $cosAngle
        }
    }

    # Массив строк, который будет содержать готовый кадр
    $result = New-Object string[] $Height

    # --- ГЛАВНЫЙ ЦИКЛ РЕНДЕРИНГА (Попиксельный обход) ---
    for ($j = 0; $j -lt $Height; $j++) {
        $lineChars = New-Object char[] $Width
        
        # Перевод экранной координаты Y в математическую (с учетом масштаба и инверсии оси Y)
        $y_screen = ($cy - $j) / $ScaleY

        for ($i = 0; $i -lt $Width; $i++) {
            # Перевод экранной координаты X в математическую
            $x_screen = ($i - $cx) / $ScaleX
            
            # Применяем смещение (offset)
            $xr = $x_screen - $X_offset
            $yr = $y_screen - $Y_offset

            # Квадраты координат текущей точки (для формул окружностей и эллипсов)
            $xr2 = [Math]::Pow($xr, 2)
            $yr2 = [Math]::Pow($yr, 2)
            $r2 = $xr2 + $yr2 # Квадрат расстояния от центра до текущей точки

            # Проверка: находится ли точка внутри внешнего эллипса
            $ellipse = ($xr2 / $ellipseX_den + $yr2 / $ellipseY_den) -le 1

            # Оптимизация: если точка вне эллипса, дальше ничего не считаем — это пустота
            if (-not $ellipse) {
                $lineChars[$i] = ' '
                continue
            }

            # Проверка: находится ли точка в центральном пустом отверстии
            $hole = $r2 -le $holeR2
            
            # Проверка: находится ли точка на внутреннем кольце
            $ring = ($r2 -ge $m2) -and ($r2 -le $ringMaxR2)

            # Проверка: принадлежит ли точка одной из лопаток
            $inBlade = $false
            # Если точка в дырке или на кольце, лопатку не проверяем (оптимизация)
            if (-not $hole -and -not $ring) {
                foreach ($blade in $rotatedBlades) {
                    # Вектор от центра лопатки до текущей точки
                    $dx = $xr - $blade.Xc
                    $dy = $yr - $blade.Yc
                    $d2 = $dx*$dx + $dy*$dy # Квадрат расстояния до центра лопатки

                    # Если точка попадает в толщину лопатки (между внутренней и внешней дугой)
                    if ($d2 -ge $QBladeBendMin -and $d2 -le $QBladeBendMax) {
                        # Проверка полуплоскости (отсекаем половину дуги с помощью нормали)
                        if (($dx * $blade.NormalX + $dy * $blade.NormalY) -ge 0) {
                            $inBlade = $true
                            break # Точка принадлежит лопатке, остальные проверять не нужно
                        }
                    }
                }
            }

            # --- ФИНАЛЬНАЯ СБОРКА ПИКСЕЛЯ ---
            # Точка закрашивается, если она:
            # (Внутри эллипса И НЕ в дырке И НЕ перекрыта лопаткой) ИЛИ (принадлежит кольцу)
            if (($ellipse -and -not $hole -and -not $inBlade) -or $ring) {
                $lineChars[$i] = '#'
            } else {
                $lineChars[$i] = ' '
            }
        }
        # Преобразуем массив символов в строку и сохраняем в результат
        $result[$j] = New-Object string(,$lineChars)
    }
    return $result
}

# ============================================================================
# 3. УПРАВЛЕНИЕ ОКНОМ КОНСОЛИ
# ============================================================================
function Set-ConsoleWindow {
    param(
        [int]$PixelWidth = 1920,    # Желаемая ширина окна в пикселях
        [int]$PixelHeight = 1080,   # Желаемая высота окна в пикселях
        [switch]$Center,            # Флаг: центрировать окно на экране
        [switch]$LockResize,        # Флаг: запретить пользователю менять размер окна
        [switch]$UnlockResize       # Флаг: разрешить пользователю менять размер окна
    )

    # Получаем дескриптор (handle) текущего окна консоли
    $hwnd = [ConsoleWin]::GetConsoleWindow()
    if ($hwnd -eq [IntPtr]::Zero) { return } # Если не удалось получить окно - выходим

    # Константы Win32 API
    $GWL_STYLE = -16             # Индекс для получения основных стилей окна
    $WS_MAXIMIZEBOX = 0x00010000 # Флаг стиля: наличие кнопки "Развернуть"
    $WS_THICKFRAME = 0x00040000  # Флаг стиля: толстая рамка (позволяет тянуть окно мышью)

    # 1. ИЗМЕНЕНИЕ РАЗМЕРА И ЦЕНТРИРОВАНИЕ
    # Выполняется, если мы не просто снимаем блокировку
    if (-not $UnlockResize) {
        # Флаг 0x0006 = SWP_NOMOVE (не двигать) | SWP_NOZORDER (не менять слой). Только ресайз.
        [ConsoleWin]::SetWindowPos($hwnd, [IntPtr]::Zero, 0, 0, $PixelWidth, $PixelHeight, 0x0006) | Out-Null

        if ($Center) {
            # Получаем текущие физические размеры окна после ресайза
            $rect = New-Object ConsoleWin+RECT
            [ConsoleWin]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
            
            # Получаем размеры основного монитора
            $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
            
            # Вычисляем ширину и высоту окна
            $w = $rect.Right - $rect.Left
            $h = $rect.Bottom - $rect.Top
            
            # Вычисляем координаты X и Y для идеального центра экрана
            $newX = [math]::Max(0, [math]::Floor(($screen.Width - $w) / 2))
            $newY = [math]::Max(0, [math]::Floor(($screen.Height - $h) / 2))

            # Флаг 0x0005 = SWP_NOSIZE (не менять размер) | SWP_NOZORDER. Только перемещение.
            [ConsoleWin]::SetWindowPos($hwnd, [IntPtr]::Zero, $newX, $newY, 0, 0, 0x0005) | Out-Null
        }
    }

    # 2. БЛОКИРОВКА / РАЗБЛОКИРОВКА ИЗМЕНЕНИЯ РАЗМЕРА
    $styleChanged = $false
    # Читаем текущие стили окна (бордюры, кнопки и т.д.)
    $currentStyle = [ConsoleWin]::GetWindowLong($hwnd, $GWL_STYLE)

    if ($LockResize) {
        # Побитовое И (с инверсией): вырезаем из текущего стиля флаги рамок и кнопки "Развернуть"
        $newStyle = $currentStyle -band (-bnot ($WS_MAXIMIZEBOX -bor $WS_THICKFRAME))
        [ConsoleWin]::SetWindowLong($hwnd, $GWL_STYLE, $newStyle) | Out-Null
        $styleChanged = $true
    }
    elseif ($UnlockResize) {
        # Побитовое ИЛИ: добавляем обратно флаги рамок и кнопки "Развернуть"
        $newStyle = $currentStyle -bor ($WS_MAXIMIZEBOX -bor $WS_THICKFRAME)
        [ConsoleWin]::SetWindowLong($hwnd, $GWL_STYLE, $newStyle) | Out-Null
        $styleChanged = $true
    }

    # 3. ПРИНУДИТЕЛЬНАЯ ПЕРЕРИСОВКА РАМКИ (КРИТИЧНО ДЛЯ АНЛОКА)
    # Если мы изменили стили, Windows должна перерисовать окно, иначе изменения не вступят в силу визуально.
    if ($styleChanged) {
        # Флаг 0x0027 = SWP_NOMOVE (0x02) | SWP_NOSIZE (0x01) | SWP_NOZORDER (0x04) | SWP_FRAMECHANGED (0x20)
        # Это заставляет систему сбросить кэш отрисовки окна и применить новые стили рамок.
        [ConsoleWin]::SetWindowPos($hwnd, [IntPtr]::Zero, 0, 0, 0, 0, 0x0027) | Out-Null
    }
}

# ============================================================================
# 4. АНИМАЦИЯ (С проверкой ТЗ: пропуск при невозможности отрисовки)
# ============================================================================
function Show-LogoAnimation {
    param(
        [int]$DurationSeconds = 2,  # Длительность анимации в секундах
        [int]$FPS = 30,             # Кадров в секунду
        [int]$Width = 100,          # Ширина логотипа в символах
        [int]$Height = 50,          # Высота логотипа в символах
        [switch]$ForceResize        # Флаг: попытаться принудительно увеличить окно
    )

    # Получаем доступ к низкоуровневому интерфейсу консоли (для работы с буфером)
    $ui = $Host.UI.RawUI

    # Попытка изменить физический размер окна, если это запрошено
    if ($ForceResize) {
        # Устанавливаем размер 1280x720, центрируем и БЛОКИРУЕМ изменение размера пользователем
        Set-ConsoleWindow -PixelWidth 1280 -PixelHeight 720 -Center -LockResize
        Start-Sleep -Milliseconds 200 # Даем ОС время применить новые размеры окна
        
        # Подгоняем внутренний символьный буфер PowerShell под новые пиксельные размеры
        try {
            # Берем максимум между размером логотипа (+5 символов запаса) и текущим размером окна
            $size = New-Object System.Management.Automation.Host.Size([math]::Max($Width + 5, $ui.WindowSize.Width), [math]::Max($Height + 5, $ui.WindowSize.Height))
            $ui.BufferSize = $size
            $ui.WindowSize = $size
        } catch {}
    }

    # СТРОГАЯ ПРОВЕРКА ПО ТЗ: Если окно всё ещё меньше логотипа (например, терминал заблокировал ресайз)
    # Мы просто выходим из функции. Анимация пропускается, основной скрипт продолжает работу.
    if ($ui.WindowSize.Width -lt $Width -or $ui.WindowSize.Height -lt $Height) {
        return 
    }

    # Расчет параметров времени
    $totalFrames = $DurationSeconds * $FPS
    $sleepTime = [int](60 / $FPS) # Задержка между кадрами в миллисекундах

    # Предрасчет отступов для центрирования логотипа внутри окна консоли
    # Вычисляется один раз до цикла, чтобы не нагружать процессор во время анимации
    $leftPad = [math]::Max(0, [math]::Floor(($ui.WindowSize.Width - $Width) / 2))
    $topPad  = [math]::Max(0, [math]::Floor(($ui.WindowSize.Height - $Height) / 2))
    
    # Строки для заполнения пустого пространства
    $emptyLine = ' ' * $ui.WindowSize.Width
    $padString = ' ' * $leftPad

    # Подготовка экрана
    Clear-Host
    try { [Console]::CursorVisible = $false } catch {} # Прячем мигающий курсор

    # --- ЦИКЛ АНИМАЦИИ ---
    for ($frame = 0; $frame -le $totalFrames; $frame++) {
        # Вычисляем текущий угол поворота (от 0 до -2*PI за всю анимацию)
        $currentAngle = -($frame / $totalFrames) * 2 * [Math]::PI
        
        # Получаем массив строк (кадр) из математической функции
        $logoFrame = Get-LogoAscii -Width $Width -Height $Height -Angle $currentAngle

        # Используем StringBuilder для формирования всего экрана в памяти.
        # Это предотвращает "мерцание" (flickering), так как мы выводим весь текст за одну операцию.
        $screenBuffer = [System.Text.StringBuilder]::new()
        
        for ($i = 0; $i -lt $ui.WindowSize.Height; $i++) {
            # Если текущая строка выше или ниже логотипа - добавляем пустую строку
            if ($i -lt $topPad -or $i -ge ($topPad + $Height)) {
                [void]$screenBuffer.AppendLine($emptyLine)
            } else {
                # Иначе берем строку логотипа, добавляем отступ слева и добиваем пробелами справа
                $line = $padString + $logoFrame[$i - $topPad]
                [void]$screenBuffer.AppendLine($line.PadRight($ui.WindowSize.Width, ' '))
            }
        }

        # Отрисовка: вместо Clear-Host (который вызывает мерцание), 
        # мы просто возвращаем каретку в левый верхний угол (0,0) и перезаписываем старый текст новым.
        [Console]::SetCursorPosition(0, 0)
        [Console]::Write($screenBuffer.ToString().TrimEnd())

        # Ждем до следующего кадра
        Start-Sleep -Milliseconds $sleepTime
    }

    # --- ЗАВЕРШЕНИЕ АНИМАЦИИ ---
    # СНИМАЕМ БЛОКИРОВКУ окна, если мы её ставили в начале
    if ($ForceResize) {
        Set-ConsoleWindow -UnlockResize
    }

    # Возвращаем курсор и очищаем экран, чтобы передать чистую консоль основному скрипту (по ТЗ)
    try { [Console]::CursorVisible = $true } catch {}
    Clear-Host 
}

# Экспортируем функции, чтобы они были доступны при вызове Import-Module
Export-ModuleMember -Function Get-LogoAscii, Show-LogoAnimation, Set-ConsoleWindow