Set-StrictMode -Version Latest

function Format-Seq {
    param([object[]]$Values)
    if ($null -eq $Values -or $Values.Count -eq 0) {
        return ""
    }
    return (($Values | ForEach-Object { [string]$_ }) -join " ")
}

function Join-Lines {
    param([string[]]$Lines)
    return (($Lines -join "`n") + "`n")
}

function Normalize-Output {
    param([string]$Text)
    if ($null -eq $Text) {
        return ""
    }
    return ([regex]::Replace($Text, "\s+", " ")).Trim()
}

function New-Case {
    param(
        [string]$Name,
        [string]$InputText,
        [string]$ExpectedText,
        [string]$Description
    )
    return [pscustomobject]@{
        name        = $Name
        input       = $InputText
        expected    = $ExpectedText
        description = $Description
        points      = 1
    }
}

function New-Problem {
    param(
        [int]$Id,
        [string]$Slug,
        [string]$Title,
        [object[]]$Cases
    )
    return [pscustomobject]@{
        id         = $Id
        slug       = $Slug
        title      = $Title
        full_score = 10
        cases      = @($Cases)
    }
}

function Solve-InsertSorted {
    param([int[]]$Arr, [int]$X)
    $result = New-Object System.Collections.Generic.List[int]
    $inserted = $false
    foreach ($v in $Arr) {
        if (-not $inserted -and $X -le $v) {
            $result.Add($X)
            $inserted = $true
        }
        $result.Add($v)
    }
    if (-not $inserted) {
        $result.Add($X)
    }
    return ,$result.ToArray()
}

function Solve-RemoveNegatives {
    param([int[]]$Arr)
    return ,@($Arr | Where-Object { $_ -ge 0 })
}

function Solve-StableNegativesFirst {
    param([int[]]$Arr)
    $neg = @($Arr | Where-Object { $_ -lt 0 })
    $nonNeg = @($Arr | Where-Object { $_ -ge 0 })
    return ,@($neg + $nonNeg)
}

function Solve-OrderedUnion {
    param([int[]]$A, [int[]]$B)
    $seen = @{}
    $result = New-Object System.Collections.Generic.List[int]
    foreach ($v in $A) {
        if (-not $seen.ContainsKey($v)) {
            $seen[$v] = $true
            $result.Add($v)
        }
    }
    foreach ($v in $B) {
        if (-not $seen.ContainsKey($v)) {
            $seen[$v] = $true
            $result.Add($v)
        }
    }
    return ,$result.ToArray()
}

function Solve-SortedUnion {
    param([int[]]$A, [int[]]$B)
    $i = 0
    $j = 0
    $result = New-Object System.Collections.Generic.List[int]
    while ($i -lt $A.Count -and $j -lt $B.Count) {
        if ($A[$i] -lt $B[$j]) {
            $result.Add($A[$i])
            $i++
        }
        elseif ($A[$i] -gt $B[$j]) {
            $result.Add($B[$j])
            $j++
        }
        else {
            $result.Add($A[$i])
            $i++
            $j++
        }
    }
    while ($i -lt $A.Count) {
        $result.Add($A[$i])
        $i++
    }
    while ($j -lt $B.Count) {
        $result.Add($B[$j])
        $j++
    }
    return ,$result.ToArray()
}

function Solve-OrderedDifference {
    param([int[]]$A, [int[]]$B)
    $setB = @{}
    foreach ($v in $B) { $setB[$v] = $true }
    return ,@($A | Where-Object { -not $setB.ContainsKey($_) })
}

function Solve-SortedDifference {
    param([int[]]$A, [int[]]$B)
    $i = 0
    $j = 0
    $result = New-Object System.Collections.Generic.List[int]
    while ($i -lt $A.Count -and $j -lt $B.Count) {
        if ($A[$i] -lt $B[$j]) {
            $result.Add($A[$i])
            $i++
        }
        elseif ($A[$i] -gt $B[$j]) {
            $j++
        }
        else {
            $i++
            $j++
        }
    }
    while ($i -lt $A.Count) {
        $result.Add($A[$i])
        $i++
    }
    return ,$result.ToArray()
}

function Solve-OrderedIntersection {
    param([int[]]$A, [int[]]$B)
    $setB = @{}
    foreach ($v in $B) { $setB[$v] = $true }
    return ,@($A | Where-Object { $setB.ContainsKey($_) })
}

function Solve-SortedIntersection {
    param([int[]]$A, [int[]]$B)
    $i = 0
    $j = 0
    $result = New-Object System.Collections.Generic.List[int]
    while ($i -lt $A.Count -and $j -lt $B.Count) {
        if ($A[$i] -lt $B[$j]) {
            $i++
        }
        elseif ($A[$i] -gt $B[$j]) {
            $j++
        }
        else {
            $result.Add($A[$i])
            $i++
            $j++
        }
    }
    return ,$result.ToArray()
}

function Solve-MergeDescending {
    param([int[]]$A, [int[]]$B)
    return ,@(($A + $B) | Sort-Object -Descending)
}

function Solve-RemoveValue {
    param([int[]]$Arr, [int]$X)
    return ,@($Arr | Where-Object { $_ -ne $X })
}

function Solve-DedupSorted {
    param([int[]]$Arr)
    $result = New-Object System.Collections.Generic.List[int]
    $hasPrev = $false
    $prev = 0
    foreach ($v in $Arr) {
        if (-not $hasPrev -or $v -ne $prev) {
            $result.Add($v)
            $prev = $v
            $hasPrev = $true
        }
    }
    return ,$result.ToArray()
}

function Solve-KthSmallest {
    param([int[]]$A, [int[]]$B, [int]$K)
    $merged = @(($A + $B) | Sort-Object)
    return $merged[$K - 1]
}

function Solve-DeletePosition {
    param([int[]]$Arr, [int]$Pos)
    if ($Arr.Count -eq 0) {
        return @()
    }
    $result = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -lt $Arr.Count; $i++) {
        if ($i -ne ($Pos - 1)) {
            $result.Add($Arr[$i])
        }
    }
    return ,$result.ToArray()
}

function Solve-RepairPrior {
    param([int[]]$Arr)
    if ($Arr.Count -eq 0) {
        return @()
    }
    $result = New-Object System.Collections.Generic.List[int]
    $result.Add($Arr[$Arr.Count - 1])
    for ($i = 0; $i -lt $Arr.Count - 1; $i++) {
        $result.Add($Arr[$i])
    }
    return ,$result.ToArray()
}

function New-InsertCase {
    param([string]$Name, [int[]]$Arr, [int]$X, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($Arr.Count) $X", (Format-Seq $Arr))) `
        -ExpectedText (Format-Seq (Solve-InsertSorted $Arr $X)) `
        -Description $Description
}

function New-SingleSeqCase {
    param([string]$Name, [int[]]$Arr, [scriptblock]$Solver, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($Arr.Count)", (Format-Seq $Arr))) `
        -ExpectedText (Format-Seq (& $Solver $Arr)) `
        -Description $Description
}

function New-SingleSeqWithValueCase {
    param([string]$Name, [int[]]$Arr, [int]$X, [scriptblock]$Solver, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($Arr.Count) $X", (Format-Seq $Arr))) `
        -ExpectedText (Format-Seq (& $Solver $Arr $X)) `
        -Description $Description
}

function New-UnorderedBinaryCase {
    param([string]$Name, [int[]]$A, [int[]]$B, [scriptblock]$Solver, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($A.Count)", (Format-Seq $A), "$($B.Count)", (Format-Seq $B))) `
        -ExpectedText (Format-Seq (& $Solver $A $B)) `
        -Description $Description
}

function New-SortedBinaryCase {
    param([string]$Name, [int[]]$A, [int[]]$B, [scriptblock]$Solver, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($A.Count) $($B.Count)", (Format-Seq $A), (Format-Seq $B))) `
        -ExpectedText (Format-Seq (& $Solver $A $B)) `
        -Description $Description
}

function New-KthCase {
    param([string]$Name, [int[]]$A, [int[]]$B, [int]$K, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($A.Count) $($B.Count)", (Format-Seq $A), (Format-Seq $B), "$K")) `
        -ExpectedText ([string](Solve-KthSmallest $A $B $K)) `
        -Description $Description
}

function New-DeleteCircularCase {
    param([string]$Name, [int[]]$Arr, [int]$Pos, [string]$Description)
    return New-Case `
        -Name $Name `
        -InputText (Join-Lines @("$($Arr.Count) $Pos", (Format-Seq $Arr))) `
        -ExpectedText (Format-Seq (Solve-DeletePosition $Arr $Pos)) `
        -Description $Description
}

function Build-ProblemBank {
    $insertTemplates = @(
        @{ Name = "case01"; Arr = @(1, 3, 5, 7); X = 6; Description = "插入到中间" },
        @{ Name = "case02"; Arr = @(2, 4, 6); X = 0; Description = "插入到开头" },
        @{ Name = "case03"; Arr = @(1, 2, 3); X = 10; Description = "插入到末尾" },
        @{ Name = "case04"; Arr = @(1, 3, 5, 7); X = 5; Description = "插入等值元素" },
        @{ Name = "case05"; Arr = @(); X = 8; Description = "空顺序表" },
        @{ Name = "case06"; Arr = @(-5, -2, 0, 9); X = -3; Description = "包含负数" },
        @{ Name = "case07"; Arr = @(4); X = 2; Description = "单元素前插" },
        @{ Name = "case08"; Arr = @(4); X = 6; Description = "单元素后插" },
        @{ Name = "case09"; Arr = @(-10, -1, 2, 8); X = 1; Description = "跨过零点插入" },
        @{ Name = "case10"; Arr = @(1, 2, 4, 6, 8); X = 2; Description = "插入重复最小段" }
    )

    $removeNegTemplates = @(
        @{ Name = "case01"; Arr = @(1, -1, 2, -3, 3, -3); Description = "常规混合" },
        @{ Name = "case02"; Arr = @(-5, -4, -3); Description = "全为负数" },
        @{ Name = "case03"; Arr = @(0, 1, 2, 3); Description = "没有负数" },
        @{ Name = "case04"; Arr = @(0, -1, 0, -2, 3); Description = "包含多个零" },
        @{ Name = "case05"; Arr = @(); Description = "空表" },
        @{ Name = "case06"; Arr = @(-1); Description = "单元素负数" },
        @{ Name = "case07"; Arr = @(0); Description = "单元素零" },
        @{ Name = "case08"; Arr = @(5, -1, 4, -2, 3, -3, 2, -4); Description = "交替出现" },
        @{ Name = "case09"; Arr = @(-10, 10, -20, 20, -30, 30); Description = "大幅度波动" },
        @{ Name = "case10"; Arr = @(1, 2, 3, -1, -2, -3); Description = "尾部连续负数" }
    )

    $negFirstTemplates = @(
        @{ Name = "case01"; Arr = @(1, -1, 2, -3, 3, -3, 4); Description = "常规稳定重排" },
        @{ Name = "case02"; Arr = @(-1, -2, -3); Description = "全为负数" },
        @{ Name = "case03"; Arr = @(0, 1, 2, 3); Description = "没有负数" },
        @{ Name = "case04"; Arr = @(0, -1, 0, -2, 0); Description = "零与负数混合" },
        @{ Name = "case05"; Arr = @(); Description = "空表" },
        @{ Name = "case06"; Arr = @(5); Description = "单元素正数" },
        @{ Name = "case07"; Arr = @(-5); Description = "单元素负数" },
        @{ Name = "case08"; Arr = @(5, -1, 4, -2, 3, -3, 2, -4); Description = "多段稳定重排" },
        @{ Name = "case09"; Arr = @(-1, 2, -3, 4, -5, 6); Description = "负正交替" },
        @{ Name = "case10"; Arr = @(0, -1, 1, -2, 2, -3, 3); Description = "跨零稳定重排" }
    )

    $unorderedBinaryTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 2); B = @(5, 1, 4, 2); Description = "教材示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2, 3); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2, 3); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "两个集合完全相同" },
        @{ Name = "case05"; A = @(5, 4, 3); B = @(2, 1); Description = "完全不相交" },
        @{ Name = "case06"; A = @(-1, 0, 2); B = @(2, -3, 4); Description = "包含负数和零" },
        @{ Name = "case07"; A = @(10); B = @(10, 20, 30); Description = "A 是 B 的子集" },
        @{ Name = "case08"; A = @(7, 8); B = @(6, 7, 8, 9); Description = "B 含部分重复元素" },
        @{ Name = "case09"; A = @(100, 50, -10); B = @(-10, 0, 100, 75); Description = "数值跨度较大" },
        @{ Name = "case10"; A = @(); B = @(); Description = "双空集" }
    )

    $sortedBinaryTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 5, 7); B = @(1, 2, 4, 5, 7); Description = "教材风格示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2, 3); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2, 3); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "完全相同" },
        @{ Name = "case05"; A = @(-5, -2, 0, 8); B = @(-3, -2, 1, 8, 10); Description = "含负数与零" },
        @{ Name = "case06"; A = @(1); B = @(2); Description = "单元素且不重合" },
        @{ Name = "case07"; A = @(2); B = @(1); Description = "单元素逆位" },
        @{ Name = "case08"; A = @(1, 4, 7, 10); B = @(2, 3, 5, 6, 8, 9); Description = "穿插合并" },
        @{ Name = "case09"; A = @(); B = @(); Description = "双空表" },
        @{ Name = "case10"; A = @(-10, -5, -1); B = @(-8, -5, 0, 3); Description = "交错且有公共元素" }
    )

    $differenceBinaryTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 2); B = @(5, 1, 4, 2); Description = "教材示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "差集为空" },
        @{ Name = "case05"; A = @(5, 4, 3, 2, 1); B = @(2, 4, 6); Description = "删除中间元素" },
        @{ Name = "case06"; A = @(-1, 0, 2); B = @(2, -3, 4); Description = "含负数和零" },
        @{ Name = "case07"; A = @(10); B = @(10, 20); Description = "单元素被删除" },
        @{ Name = "case08"; A = @(7, 8, 9); B = @(6, 7, 8); Description = "仅剩尾元素" },
        @{ Name = "case09"; A = @(100, 50, -10); B = @(-10, 0, 100, 75); Description = "仅保留中间元素" },
        @{ Name = "case10"; A = @(); B = @(); Description = "双空集" }
    )

    $sortedDifferenceTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 5, 7); B = @(1, 2, 4, 5, 9); Description = "教材风格示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2, 3); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2, 3); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "差集为空" },
        @{ Name = "case05"; A = @(-5, -2, 0, 8); B = @(-3, -2, 1, 8, 10); Description = "含负数与零" },
        @{ Name = "case06"; A = @(1); B = @(2); Description = "单元素保留" },
        @{ Name = "case07"; A = @(2); B = @(1); Description = "单元素保留 2" },
        @{ Name = "case08"; A = @(1, 4, 7, 10); B = @(2, 3, 5, 6, 8, 9); Description = "完全不相交" },
        @{ Name = "case09"; A = @(-10, -5, -1); B = @(-10, -5, -1); Description = "全部删除" },
        @{ Name = "case10"; A = @(-10, -5, -1, 0, 3); B = @(-8, -5, 0); Description = "保留首尾和中间" }
    )

    $intersectionBinaryTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 2); B = @(5, 1, 4, 2); Description = "教材示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "完全相同" },
        @{ Name = "case05"; A = @(5, 4, 3, 2, 1); B = @(2, 4, 6); Description = "保持 A 中顺序" },
        @{ Name = "case06"; A = @(-1, 0, 2); B = @(2, -3, 4); Description = "仅一个公共元素" },
        @{ Name = "case07"; A = @(10); B = @(10, 20); Description = "单元素相交" },
        @{ Name = "case08"; A = @(7, 8, 9); B = @(6, 7, 8); Description = "前缀相交" },
        @{ Name = "case09"; A = @(100, 50, -10); B = @(-10, 0, 100, 75); Description = "顺序不变" },
        @{ Name = "case10"; A = @(); B = @(); Description = "双空集" }
    )

    $sortedIntersectionTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 5, 7); B = @(1, 2, 4, 5, 7); Description = "教材风格示例" },
        @{ Name = "case02"; A = @(); B = @(1, 2, 3); Description = "A 为空" },
        @{ Name = "case03"; A = @(1, 2, 3); B = @(); Description = "B 为空" },
        @{ Name = "case04"; A = @(1, 2, 3); B = @(1, 2, 3); Description = "完全相同" },
        @{ Name = "case05"; A = @(-5, -2, 0, 8); B = @(-3, -2, 1, 8, 10); Description = "含负数与零" },
        @{ Name = "case06"; A = @(1); B = @(2); Description = "没有交集" },
        @{ Name = "case07"; A = @(2); B = @(1, 2, 3); Description = "单元素相交" },
        @{ Name = "case08"; A = @(1, 4, 7, 10); B = @(2, 3, 5, 6, 8, 9); Description = "完全不相交" },
        @{ Name = "case09"; A = @(-10, -5, -1); B = @(-10, -5, -1); Description = "全部相交" },
        @{ Name = "case10"; A = @(-10, -5, -1, 0, 3); B = @(-8, -5, 0); Description = "中间相交" }
    )

    $mergeDescTemplates = @(
        @{ Name = "case01"; A = @(1, 3, 5, 7); B = @(2, 4, 6); Description = "基础归并" },
        @{ Name = "case02"; A = @(1, 3, 5, 7); B = @(1, 2, 4, 5, 7); Description = "跨表有重复值" },
        @{ Name = "case03"; A = @(-5, -2, 0); B = @(-4, -1, 3); Description = "含负数与零" },
        @{ Name = "case04"; A = @(1); B = @(2); Description = "两个单元素" },
        @{ Name = "case05"; A = @(2); B = @(1); Description = "单元素逆位" },
        @{ Name = "case06"; A = @(1, 2, 3); B = @(4, 5, 6); Description = "两段完全分离" },
        @{ Name = "case07"; A = @(10); B = @(10); Description = "两个相等单元素" },
        @{ Name = "case08"; A = @(-10, -5, -1); B = @(-8, -5, 0, 3); Description = "重复负数" },
        @{ Name = "case09"; A = @(1, 4, 7, 10); B = @(2, 3, 5, 6, 8, 9); Description = "穿插归并" },
        @{ Name = "case10"; A = @(0); B = @(0); Description = "双零元素" }
    )

    $removeValueTemplates = @(
        @{ Name = "case01"; Arr = @(1, 2, 2, 3, 1); X = 2; Description = "删除多个中间值" },
        @{ Name = "case02"; Arr = @(5, 5, 5); X = 5; Description = "全部删除" },
        @{ Name = "case03"; Arr = @(1, 2, 3); X = 4; Description = "删除不存在的值" },
        @{ Name = "case04"; Arr = @(); X = 1; Description = "空链表" },
        @{ Name = "case05"; Arr = @(0, -1, 0, -2, 0); X = 0; Description = "删除零" },
        @{ Name = "case06"; Arr = @(7); X = 7; Description = "单元素删除" },
        @{ Name = "case07"; Arr = @(7); X = 8; Description = "单元素保留" },
        @{ Name = "case08"; Arr = @(1, 2, 3, 2, 4, 2, 5); X = 2; Description = "多处删除" },
        @{ Name = "case09"; Arr = @(-3, -2, -1); X = -2; Description = "删除负数" },
        @{ Name = "case10"; Arr = @(1, 1, 1, 2, 1); X = 1; Description = "保留孤立值" }
    )

    $dedupTemplates = @(
        @{ Name = "case01"; Arr = @(1, 2, 2, 2, 3, 5, 5); Description = "教材风格示例" },
        @{ Name = "case02"; Arr = @(1, 1, 1, 1); Description = "全部相同" },
        @{ Name = "case03"; Arr = @(1, 2, 3, 4); Description = "本身无重复" },
        @{ Name = "case04"; Arr = @(); Description = "空双链表" },
        @{ Name = "case05"; Arr = @(0, 0, 1, 1, 2, 2, 3, 3); Description = "每个值重复两次" },
        @{ Name = "case06"; Arr = @(-5, -5, -3, -3, -3, 0, 1, 1); Description = "含负数与多重重复" },
        @{ Name = "case07"; Arr = @(9); Description = "单元素" },
        @{ Name = "case08"; Arr = @(1, 1, 2, 3, 3, 4, 4, 4, 5); Description = "中后段重复" },
        @{ Name = "case09"; Arr = @(-1, 0, 0, 0, 0); Description = "尾部大量重复" },
        @{ Name = "case10"; Arr = @(2, 2); Description = "双元素相同" }
    )

    $kthTemplates = @(
        @{ Name = "case01"; A = @(1, 3); B = @(2, 4, 6, 8, 10); K = 2; Description = "教材示例" },
        @{ Name = "case02"; A = @(1, 5, 9); B = @(2, 4, 6, 8); K = 1; Description = "取最小值" },
        @{ Name = "case03"; A = @(1, 5, 9); B = @(2, 4, 6, 8); K = 7; Description = "取最大值" },
        @{ Name = "case04"; A = @(-5, -1, 3); B = @(-4, 0, 2, 10); K = 4; Description = "含负数与零" },
        @{ Name = "case05"; A = @(1); B = @(2); K = 2; Description = "双单元素取大者" },
        @{ Name = "case06"; A = @(2); B = @(1); K = 1; Description = "双单元素取小者" },
        @{ Name = "case07"; A = @(1, 4, 7, 10); B = @(2, 3, 5, 6, 8, 9); K = 10; Description = "取最后一个元素" },
        @{ Name = "case08"; A = @(-10, -5, -1); B = @(-8, 0, 3); K = 5; Description = "边界附近的第 k 小" },
        @{ Name = "case09"; A = @(1, 2, 3, 4, 5); B = @(6, 7, 8, 9, 10); K = 6; Description = "两段不相交" },
        @{ Name = "case10"; A = @(10, 20, 30); B = @(-10, 0, 40, 50); K = 3; Description = "前缀由 B 提供" }
    )

    $deleteCircularTemplates = @(
        @{ Name = "case01"; Arr = @(1, 2, 3, 4, 5); Pos = 3; Description = "删除中间结点" },
        @{ Name = "case02"; Arr = @(1, 2, 3, 4, 5); Pos = 1; Description = "删除首元结点" },
        @{ Name = "case03"; Arr = @(1, 2, 3, 4, 5); Pos = 5; Description = "删除尾结点" },
        @{ Name = "case04"; Arr = @(8, 9); Pos = 1; Description = "长度为 2 删除首元" },
        @{ Name = "case05"; Arr = @(8, 9); Pos = 2; Description = "长度为 2 删除尾元" },
        @{ Name = "case06"; Arr = @(-1, 0, 1); Pos = 2; Description = "删除零值结点" },
        @{ Name = "case07"; Arr = @(7, 8, 9, 10); Pos = 4; Description = "删除尾部" },
        @{ Name = "case08"; Arr = @(7, 8, 9, 10); Pos = 2; Description = "删除次首结点" },
        @{ Name = "case09"; Arr = @(5, 6, 7); Pos = 1; Description = "再次验证删除头后继" },
        @{ Name = "case10"; Arr = @(-5, -4, -3, -2); Pos = 1; Description = "全负数链表" }
    )

    $repairPriorTemplates = @(
        @{ Name = "case01"; Arr = @(1, 3, 5, 7, 9); Description = "基础循环右移" },
        @{ Name = "case02"; Arr = @(8, 9); Description = "长度为 2" },
        @{ Name = "case03"; Arr = @(-1, 0, 1); Description = "含负数与零" },
        @{ Name = "case04"; Arr = @(42, 100, 7, 8); Description = "无序取值" },
        @{ Name = "case05"; Arr = @(5, 4, 3, 2, 1); Description = "递减输入" },
        @{ Name = "case06"; Arr = @(-10, -5, -1, 0, 3); Description = "跨过零点" },
        @{ Name = "case07"; Arr = @(11, 22, 33, 44, 55, 66); Description = "偶数长度" },
        @{ Name = "case08"; Arr = @(2, 4, 6, 8); Description = "规则等差数列" },
        @{ Name = "case09"; Arr = @(99, 1); Description = "短链表验证" },
        @{ Name = "case10"; Arr = @(7, 14, 21); Description = "三元素循环" }
    )

    $problems = @(
        (New-Problem 1 "p01_insert_sorted_seq" "递增顺序表插入" (
            $insertTemplates | ForEach-Object { New-InsertCase $_.Name $_.Arr $_.X $_.Description }
        )),
        (New-Problem 2 "p02_remove_negatives_seq" "顺序表删除所有负数" (
            $removeNegTemplates | ForEach-Object { New-SingleSeqCase $_.Name $_.Arr ${function:Solve-RemoveNegatives} $_.Description }
        )),
        (New-Problem 3 "p03_negatives_first_seq" "顺序表负数前移" (
            $negFirstTemplates | ForEach-Object { New-SingleSeqCase $_.Name $_.Arr ${function:Solve-StableNegativesFirst} $_.Description }
        )),
        (New-Problem 4 "p04_union_seq" "顺序表集合并集" (
            $unorderedBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedUnion} $_.Description }
        )),
        (New-Problem 5 "p05_union_sorted_seq" "递增顺序表集合并集" (
            $sortedBinaryTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedUnion} $_.Description }
        )),
        (New-Problem 6 "p06_difference_seq" "顺序表集合差集" (
            $differenceBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedDifference} $_.Description }
        )),
        (New-Problem 7 "p07_difference_sorted_seq" "递增顺序表集合差集" (
            $sortedDifferenceTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedDifference} $_.Description }
        )),
        (New-Problem 8 "p08_intersection_seq" "顺序表集合交集" (
            $intersectionBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedIntersection} $_.Description }
        )),
        (New-Problem 9 "p09_intersection_sorted_seq" "递增顺序表集合交集" (
            $sortedIntersectionTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedIntersection} $_.Description }
        )),
        (New-Problem 10 "p10_merge_desc_seq" "两个递增顺序表合并为递减顺序表" (
            $mergeDescTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-MergeDescending} $_.Description }
        )),
        (New-Problem 11 "p11_remove_value_list" "单链表删除指定值结点" (
            $removeValueTemplates | ForEach-Object { New-SingleSeqWithValueCase $_.Name $_.Arr $_.X ${function:Solve-RemoveValue} $_.Description }
        )),
        (New-Problem 12 "p12_negatives_first_list" "单链表负数前移" (
            $negFirstTemplates | ForEach-Object { New-SingleSeqCase $_.Name $_.Arr ${function:Solve-StableNegativesFirst} $_.Description }
        )),
        (New-Problem 13 "p13_union_list" "单链表集合并集" (
            $unorderedBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedUnion} $_.Description }
        )),
        (New-Problem 14 "p14_union_sorted_list" "递增单链表集合并集" (
            $sortedBinaryTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedUnion} $_.Description }
        )),
        (New-Problem 15 "p15_difference_list" "单链表集合差集" (
            $differenceBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedDifference} $_.Description }
        )),
        (New-Problem 16 "p16_difference_sorted_list" "递增单链表集合差集" (
            $sortedDifferenceTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedDifference} $_.Description }
        )),
        (New-Problem 17 "p17_intersection_list" "单链表集合交集" (
            $intersectionBinaryTemplates | ForEach-Object { New-UnorderedBinaryCase $_.Name $_.A $_.B ${function:Solve-OrderedIntersection} $_.Description }
        )),
        (New-Problem 18 "p18_intersection_sorted_list" "递增单链表集合交集" (
            $sortedIntersectionTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-SortedIntersection} $_.Description }
        )),
        (New-Problem 19 "p19_merge_desc_list" "两个递增单链表合并为递减单链表" (
            $mergeDescTemplates | ForEach-Object { New-SortedBinaryCase $_.Name $_.A $_.B ${function:Solve-MergeDescending} $_.Description }
        )),
        (New-Problem 20 "p20_dedup_dlist" "递增双链表删除重复值" (
            $dedupTemplates | ForEach-Object { New-SingleSeqCase $_.Name $_.Arr ${function:Solve-DedupSorted} $_.Description }
        )),
        (New-Problem 21 "p21_kth_dlist" "两个递增双链表中第 k 小的元素" (
            $kthTemplates | ForEach-Object { New-KthCase $_.Name $_.A $_.B $_.K $_.Description }
        )),
        (New-Problem 22 "p22_delete_circular_slist" "循环单链表删除指定结点" (
            $deleteCircularTemplates | ForEach-Object { New-DeleteCircularCase $_.Name $_.Arr $_.Pos $_.Description }
        )),
        (New-Problem 23 "p23_repair_prior_dlist" "修复循环双链表的 prior 指针" (
            $repairPriorTemplates | ForEach-Object {
                New-Case `
                    -Name $_.Name `
                    -InputText (Join-Lines @("$($_.Arr.Count)", (Format-Seq $_.Arr))) `
                    -ExpectedText (Format-Seq (Solve-RepairPrior $_.Arr)) `
                    -Description $_.Description
            }
        ))
    )

    return $problems
}

function Get-ProblemBank {
    if (-not (Get-Variable -Name ProblemBankCache -Scope Script -ErrorAction SilentlyContinue)) {
        $script:ProblemBankCache = Build-ProblemBank
    }
    return $script:ProblemBankCache
}

function Get-ProblemById {
    param([int]$Id)
    return (Get-ProblemBank | Where-Object { $_.id -eq $Id } | Select-Object -First 1)
}




