# ================================================================
#  BENCHMARK (testes reais de processador, memória e disco)
#  O código de medição é C#, compilado só na primeira vez que o teste roda
#  (se o Windows recusar, só o benchmark fica indisponível; o app segue).
#  - Processador: SHA-256 em 1 MB, em MB/s, num núcleo e em todos ao mesmo tempo.
#  - Memória: cópia de 256 MB, em GB/s.
#  - Disco: arquivo de 512 MB no disco do Windows, SEM o cache do Windows
#    (gravação e leitura sequenciais em MB/s e leitura aleatória de 4 KB em IOPS).
#  Cada teste guarda as condições: modo, tomada/bateria, temperatura, pontuação.
#  Comparação sempre contra a referência; variação de até 5% é ruído normal.
# ================================================================
$script:CodigoBench = @'
using System;
using System.Runtime.InteropServices;
namespace Misa {
  // Testes de desempenho de verdade (sem números inventados): processador, memória e disco
  public static class Bench {
    static double HashPorSeg(int ms) {
      var sha = System.Security.Cryptography.SHA256.Create();
      byte[] b = new byte[1 << 20]; new Random(7).NextBytes(b);
      sha.ComputeHash(b);
      var sw = System.Diagnostics.Stopwatch.StartNew(); long n = 0;
      while (sw.ElapsedMilliseconds < ms) { sha.ComputeHash(b); n++; }
      return n / sw.Elapsed.TotalSeconds; // MB/s de SHA-256
    }
    public static double CpuUm(int ms) { return HashPorSeg(ms); }
    public static double CpuTodos(int ms) {
      int t = Environment.ProcessorCount; double[] r = new double[t];
      var th = new System.Threading.Thread[t];
      for (int i = 0; i < t; i++) { int k = i; th[k] = new System.Threading.Thread(() => { r[k] = HashPorSeg(ms); }); th[k].Start(); }
      double soma = 0; for (int i = 0; i < t; i++) { th[i].Join(); soma += r[i]; }
      return soma;
    }
    // Cópia de memória: GB/s (lê + grava conta uma vez, como os testes "copy")
    public static double Ram(int mb, int ms) {
      byte[] a = new byte[mb << 20], b = new byte[mb << 20];
      Buffer.BlockCopy(a, 0, b, 0, a.Length);
      // 3 rodadas, vale a melhor: um programa acordando no meio não derruba o resultado
      double melhor = 0;
      for (int r = 0; r < 3; r++) {
        var sw = System.Diagnostics.Stopwatch.StartNew(); long bytes = 0;
        while (sw.ElapsedMilliseconds < ms / 3) { Buffer.BlockCopy(a, 0, b, 0, a.Length); bytes += a.Length; }
        double v = bytes / sw.Elapsed.TotalSeconds / 1e9; if (v > melhor) melhor = v;
      }
      return melhor;
    }
    // Disco sem o cache do Windows (FILE_FLAG_NO_BUFFERING + buffer alinhado de VirtualAlloc)
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateFile(string n, uint acc, uint share, IntPtr sec, uint disp, uint flags, IntPtr tpl);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool ReadFile(IntPtr h, IntPtr buf, uint n, out uint lidos, IntPtr ov);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteFile(IntPtr h, IntPtr buf, uint n, out uint esc, IntPtr ov);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool SetFilePointerEx(IntPtr h, long dist, IntPtr novo, uint modo);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool FlushFileBuffers(IntPtr h);
    [DllImport("kernel32.dll")] static extern IntPtr VirtualAlloc(IntPtr a, UIntPtr t, uint tipo, uint prot);
    [DllImport("kernel32.dll")] static extern bool VirtualFree(IntPtr a, UIntPtr t, uint tipo);
    const uint LER = 0x80000000, GRAVAR = 0x40000000, SEM_CACHE = 0x20000000, DIRETO = 0x80000000;
    // Devolve { gravação MB/s, leitura MB/s, leitura aleatória 4K IOPS }
    public static double[] Disco(string arquivo, int mb, int msAleatorio) {
      double[] r = new double[3];
      uint bloco = 4u << 20;
      IntPtr buf = VirtualAlloc(IntPtr.Zero, (UIntPtr)bloco, 0x3000, 0x04);
      if (buf == IntPtr.Zero) throw new Exception("sem memória para o teste");
      try {
        byte[] lixo = new byte[bloco]; new Random(3).NextBytes(lixo); Marshal.Copy(lixo, 0, buf, (int)bloco);
        int blocos = Math.Max(1, (mb << 20) / (int)bloco);
        IntPtr h = CreateFile(arquivo, GRAVAR, 0, IntPtr.Zero, 2, SEM_CACHE | DIRETO, IntPtr.Zero);
        if (h == new IntPtr(-1)) throw new Exception("não consegui criar o arquivo de teste (" + Marshal.GetLastWin32Error() + ")");
        var sw = System.Diagnostics.Stopwatch.StartNew(); uint x;
        for (int i = 0; i < blocos; i++) { if (!WriteFile(h, buf, bloco, out x, IntPtr.Zero)) { CloseHandle(h); throw new Exception("falha ao gravar (" + Marshal.GetLastWin32Error() + ")"); } }
        FlushFileBuffers(h); r[0] = (double)blocos * 4 / sw.Elapsed.TotalSeconds; CloseHandle(h);
        h = CreateFile(arquivo, LER, 1, IntPtr.Zero, 3, SEM_CACHE, IntPtr.Zero);
        if (h == new IntPtr(-1)) throw new Exception("não consegui abrir o arquivo de teste");
        sw.Restart();
        for (int i = 0; i < blocos; i++) { if (!ReadFile(h, buf, bloco, out x, IntPtr.Zero) || x == 0) break; }
        r[1] = (double)blocos * 4 / sw.Elapsed.TotalSeconds;
        var rnd = new Random(11); long setores = ((long)blocos * bloco) / 4096; long ops = 0;
        sw.Restart();
        while (sw.ElapsedMilliseconds < msAleatorio) {
          long pos = (long)(rnd.NextDouble() * setores) * 4096;
          SetFilePointerEx(h, pos, IntPtr.Zero, 0);
          if (!ReadFile(h, buf, 4096, out x, IntPtr.Zero)) break; ops++;
        }
        r[2] = ops / sw.Elapsed.TotalSeconds;
        CloseHandle(h);
      } finally {
        VirtualFree(buf, UIntPtr.Zero, 0x8000);
        try { System.IO.File.Delete(arquivo); } catch { }
      }
      return r;
    }
  }
}
'@
$script:BenchAppAberto = Get-Date
$script:ArqBench = Join-Path $script:DataDir 'benchmark.jsonl'
$script:BenchSync = [hashtable]::Synchronized(@{ Pct = 0; Fase = '' })

function Initialize-BenchTipo {
    if ('Misa.Bench' -as [type]) { return $true }
    try { Add-Type -TypeDefinition $script:CodigoBench -ErrorAction Stop; return $true }
    catch { $script:BenchErro = $_.Exception.Message; Write-ErroLog ('Benchmark (compilar): ' + $_.Exception.Message); return $false }
}

$script:WorkBench = {
    param($a)
    $S = $a.Sync
    $r = @{ Erro = $null }
    try {
        if ($a.Cpu) {
            $S.Fase = 'Processador: um núcleo...'; $S.Pct = 5
            $r.Cpu1 = [math]::Round([Misa.Bench]::CpuUm(4000), 1)
            $S.Fase = 'Processador: todos os núcleos...'; $S.Pct = 25
            $r.CpuN = [math]::Round([Misa.Bench]::CpuTodos(5000), 1)
        }
        if ($a.Ram) {
            $S.Fase = 'Memória...'; $S.Pct = 50
            $r.Ram = [math]::Round([Misa.Bench]::Ram(256, 4500), 2)
            [GC]::Collect()
        }
        if ($a.Disco) {
            $S.Fase = 'Disco: gravando e lendo 512 MB...'; $S.Pct = 62
            $livre = (Get-PSDrive -Name ($env:SystemDrive.TrimEnd(':')) -ErrorAction SilentlyContinue).Free
            if ($livre -and $livre -lt 2GB) { throw 'menos de 2 GB livres no disco do Windows; libere espaço para testar o disco' }
            $arq = Join-Path $env:TEMP ('misa_bench_' + [guid]::NewGuid().ToString('N').Substring(0, 6) + '.tmp')
            $d = [Misa.Bench]::Disco($arq, 512, 4000)
            $r.DiscoGrava = [math]::Round($d[0]); $r.DiscoLe = [math]::Round($d[1]); $r.Iops = [math]::Round($d[2])
        }
        $S.Pct = 100; $S.Fase = 'Pronto'
    } catch { $r.Erro = $_.Exception.Message }
    return $r
}

$script:ItensBench = @(
    @{ K = 'Cpu1'; T = 'Processador · 1 núcleo'; U = 'MB/s'; Ic = 0xE950; Dica = 'Rapidez de um núcleo: abrir programas, jogos que usam poucos núcleos, plugins de áudio.' }
    @{ K = 'CpuN'; T = 'Processador · todos'; U = 'MB/s'; Ic = 0xE950; Dica = 'Todos os núcleos juntos: renderizar, exportar, compactar, muitas faixas na DAW.' }
    @{ K = 'Ram'; T = 'Memória'; U = 'GB/s'; Ic = 0xE964; Dica = 'Velocidade da RAM. Dual channel e frequência mudam muito este número.' }
    @{ K = 'DiscoLe'; T = 'Disco · leitura'; U = 'MB/s'; Ic = 0xEDA2; Dica = 'Leitura sequencial sem cache: abrir arquivos grandes, carregar jogos.' }
    @{ K = 'DiscoGrava'; T = 'Disco · gravação'; U = 'MB/s'; Ic = 0xEDA2; Dica = 'Gravação sequencial sem cache: copiar, salvar e exportar arquivos grandes.' }
    @{ K = 'Iops'; T = 'Disco · aleatório 4K'; U = 'IOPS'; Ic = 0xEDA2; Dica = 'Leituras pequenas espalhadas: é o que deixa o Windows "esperto" no dia a dia.' }
)

function Get-BenchHist {
    if (-not (Test-Path $script:ArqBench)) { return @() }
    $l = @(); foreach ($x in @(Get-Content -LiteralPath $script:ArqBench -Encoding UTF8 -ErrorAction SilentlyContinue)) { if ($x) { try { $l += ($x | ConvertFrom-Json) } catch {} } }
    return $l
}
# Referência: a escolhida pelo usuário ou o primeiro teste que mediu aquele item
function Get-BenchRef([string]$K, $Hist) {
    $id = Get-Config 'bench_ref' ''
    if ($id) { $x = $Hist | Where-Object { $_.id -eq $id } | Select-Object -First 1; if ($x -and $null -ne $x.$K) { return $x } }
    return ($Hist | Where-Object { $null -ne $_.$K } | Select-Object -First 1)
}

function Start-Bench([bool]$Cpu, [bool]$Ram, [bool]$Disco) {
    $o = $script:UI
    if ($script:BenchRodando) { return }
    if (-not (Initialize-BenchTipo)) { Avisar ('O teste não pôde ser preparado neste PC: ' + $script:BenchErro) 'Benchmark indisponível' 'aviso'; return }
    if (-not (Enter-Operacao 'Benchmark')) { return }
    $script:BenchRodando = $true
    foreach ($b in @($o.BtnBenchTudo, $o.BtnBenchCpu, $o.BtnBenchRam, $o.BtnBenchDisco)) { $b.IsEnabled = $false }
    $o.BenchTitulo.Text = 'Testando... não mexa no PC até terminar'
    $o.BenchSub.Text = 'Abrir programas durante o teste deixa o resultado menor do que o real.'
    if ($ocupado) { $o.BenchSub.Text = 'Atenção: o PC está ocupado agora (ou o app acabou de abrir). O resultado deve sair menor que o real; para comparar, repita daqui a pouco.' }
    $o.BenchBarra.Value = 0; $o.BenchBarraLinha.Visibility = 'Visible'
    $script:BenchSync.Pct = 0; $script:BenchSync.Fase = 'Começando...'
    $script:BenchCond = @{
        modo = (Get-ModoAtual); tomada = $null; temp0 = $script:Sync.Temp; pontuacao = (Get-Pontuacao)
        resfriando = (Test-Resfriando); cpu0 = $null
    }
    if ($null -ne $script:Sync.Cpu) { $script:BenchCond.cpu0 = [int][math]::Round([double]$script:Sync.Cpu) }
    # Recém-aberto ou ocupado: o teste roda, mas avisa que vai dar menos que o real
    $ocupado = ($script:BenchCond.cpu0 -ge 25) -or (((Get-Date) - $script:BenchAppAberto).TotalSeconds -lt 90)
    try { $script:BenchCond.tomada = ([System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus.ToString() -eq 'Online') } catch {}
    $script:TimerBench.Start()
    Start-Async -Work $script:WorkBench -Arg @{ Sync = $script:BenchSync; Cpu = $Cpu; Ram = $Ram; Disco = $Disco } -Done {
        param($r)
        $script:BenchRodando = $false
        $script:TimerBench.Stop()
        Exit-Operacao
        $o = $script:UI
        foreach ($b in @($o.BtnBenchTudo, $o.BtnBenchCpu, $o.BtnBenchRam, $o.BtnBenchDisco)) { $b.IsEnabled = $true }
        $o.BenchBarraLinha.Visibility = 'Collapsed'
        if (-not $r -or $r.Erro) {
            $e = 'o teste parou no meio'; if ($r -and $r.Erro) { $e = $r.Erro }
            $o.BenchTitulo.Text = 'O teste não terminou'
            $o.BenchSub.Text = $e
            Write-ErroLog ('Benchmark: ' + $e)
            return
        }
        $c = $script:BenchCond
        $reg = [ordered]@{ id = ([guid]::NewGuid().ToString('N')).Substring(0, 8); data = (Get-Date).ToString('s'); versao = $script:Versao
            modo = $c.modo; tomada = $c.tomada; resfriando = $c.resfriando; cpu0 = $c.cpu0; temp0 = $c.temp0; temp1 = $script:Sync.Temp; pontuacao = $c.pontuacao }
        foreach ($i in $script:ItensBench) { if ($null -ne $r[$i.K]) { $reg[$i.K] = $r[$i.K] } }
        try { Add-Content -LiteralPath $script:ArqBench -Value ($reg | ConvertTo-Json -Compress) -Encoding UTF8 } catch {}
        Write-Log 'INFO' ('Benchmark: ' + (($script:ItensBench | Where-Object { $null -ne $r[$_.K] } | ForEach-Object { '{0}={1} {2}' -f $_.K, $r[$_.K], $_.U }) -join ', ') + " | modo $($c.modo)")
        $o.BenchTitulo.Text = 'Teste concluído'
        $o.BenchSub.Text = 'Resultados abaixo, comparados com a sua referência. Até 5% de diferença é variação normal entre um teste e outro.'
        Load-Bench
    }
}
$script:TimerBench = New-Object Windows.Threading.DispatcherTimer
$script:TimerBench.Interval = [TimeSpan]::FromMilliseconds(300)
$script:TimerBench.Add_Tick({
    $o = $script:UI
    $o.BenchBarra.BeginAnimation([Windows.Controls.Primitives.RangeBase]::ValueProperty, (New-Anim $o.BenchBarra.Value ([double]$script:BenchSync.Pct) 280))
    $o.BenchFase.Text = [string]$script:BenchSync.Fase
})

function Format-NumBench($v, [string]$U) {
    if ($null -eq $v) { return '—' }
    if ($U -eq 'GB/s') { return ('{0:N1}' -f [double]$v) }
    return ('{0:N0}' -f [double]$v)
}
function Load-Bench {
    $o = $script:UI
    $h = @(Get-BenchHist)
    $ult = $h | Select-Object -Last 1
    $o.BenchGrade.Children.Clear()
    foreach ($i in $script:ItensBench) {
        $c = New-Card; $c.Margin = '0,0,0,12'
        $sp = New-Object Windows.Controls.StackPanel
        $topo = New-Object Windows.Controls.StackPanel; $topo.Orientation = 'Horizontal'; $topo.HorizontalAlignment = 'Center'
        $ic = New-Icone $i.Ic 13 '#8B93A1'; $ic.Margin = '0,1,8,0'
        [void]$topo.Children.Add($ic); [void]$topo.Children.Add((New-Tb $i.T.ToUpper() 11 'SemiBold' '#8B93A1'))
        [void]$sp.Children.Add($topo)
        $v = $null; if ($ult) { $v = $ult.($i.K) }
        $linha = New-Object Windows.Controls.StackPanel; $linha.Orientation = 'Horizontal'; $linha.Margin = '0,8,0,0'; $linha.HorizontalAlignment = 'Center'
        [void]$linha.Children.Add((New-Tb (Format-NumBench $v $i.U) 26 'Bold'))
        $un = New-Tb (' ' + $i.U) 12.5 'Normal' '#8B93A1'; $un.VerticalAlignment = 'Bottom'; $un.Margin = '4,0,0,5'
        [void]$linha.Children.Add($un)
        [void]$sp.Children.Add($linha)
        $ref = Get-BenchRef $i.K $h
        $txt = 'Ainda sem teste.'; $cor = '#6E7684'
        if ($null -ne $v -and $ref -and $ref.id -ne $ult.id -and [double]$ref.($i.K) -gt 0) {
            $d = 100 * ([double]$v - [double]$ref.($i.K)) / [double]$ref.($i.K)
            if ([math]::Abs($d) -lt 5) { $txt = ('{0:+0;-0;0}% · igual à referência (variação normal)' -f $d); $cor = '#8B93A1' }
            elseif ($d -gt 0) { $txt = ('{0:+0}% melhor que a referência ({1})' -f $d, (Format-NumBench $ref.($i.K) $i.U)); $cor = '#3DD68C' }
            else { $txt = ('{0:0}% pior que a referência ({1})' -f $d, (Format-NumBench $ref.($i.K) $i.U)); $cor = '#F0B429' }
        } elseif ($null -ne $v) { $txt = 'Este teste é a referência. Teste de novo depois de otimizar para comparar.' }
        $t = New-Tb $txt 11.5 'Normal' $cor; $t.Margin = '0,6,0,0'; $t.TextWrapping = 'Wrap'; $t.TextAlignment = 'Center'
        [void]$sp.Children.Add($t)
        $c.Child = $sp; $c.ToolTip = $i.Dica
        [void]$o.BenchGrade.Children.Add($c)
    }
    Set-EspacoGrade $o.BenchGrade 12
    # Histórico
    $p = $o.BenchHist; $p.Children.Clear()
    if ($h.Count -eq 0) { [void]$p.Children.Add((New-Tb 'Nenhum teste ainda.' 13 'Normal' '#8B93A1')); return }
    $refId = Get-Config 'bench_ref' ''
    $lista = @($h); [array]::Reverse($lista)
    foreach ($x in ($lista | Select-Object -First 20)) {
        $g = New-Object Windows.Controls.Grid; $g.Margin = '0,5,0,5'
        foreach ($w in @('*', 'Auto')) { $cd = New-Object Windows.Controls.ColumnDefinition; $cd.Width = $w; $g.ColumnDefinitions.Add($cd) }
        $sp = New-Object Windows.Controls.StackPanel
        $quando = ''; try { $quando = ([datetime]$x.data).ToString('dd/MM/yyyy HH:mm') } catch {}
        $nomeModo = $script:Modos[[string]$x.modo].Nome; if (-not $nomeModo) { $nomeModo = [string]$x.modo }
        $cond = '{0} · modo {1} · {2}{3}{4}' -f $quando, $nomeModo, $(if ($x.tomada) { 'na tomada' } elseif ($x.tomada -eq $false) { 'na bateria' } else { '' }), $(if ($x.temp0) { (' · ' + $x.temp0 + ' → ' + $x.temp1 + ' °C') } else { '' }), $(if ($x.resfriando) { ' · resfriando' } else { '' })
        if ($x.cpu0 -ge 25) { $cond += ' · PC ocupado (' + $x.cpu0 + '%)' }
        $tt = New-Tb $cond 12.5 'SemiBold' '#ECEEF2'
        if ($x.id -eq $refId -or (-not $refId -and $x.id -eq $h[0].id)) { $tt.Text += '   (referência)'; $tt.Foreground = Brush '#E5B256' }
        [void]$sp.Children.Add($tt)
        $vals = @(); foreach ($i in $script:ItensBench) { if ($null -ne $x.($i.K)) { $vals += ('{0}: {1} {2}' -f $i.T, (Format-NumBench $x.($i.K) $i.U), $i.U) } }
        $vv = New-Tb ($vals -join '   ·   ') 11.5 'Normal' '#8B93A1'; $vv.TextWrapping = 'Wrap'; $vv.Margin = '0,2,0,0'
        [void]$sp.Children.Add($vv)
        [void]$g.Children.Add($sp)
        $b = New-Btn 'Usar como referência' $false $x.id { Set-Config 'bench_ref' ([string]$this.Tag); Show-Toast 'Referência trocada.' 'info'; Load-Bench }
        $b.VerticalAlignment = 'Center'; $b.Margin = '12,0,0,0'
        [Windows.Controls.Grid]::SetColumn($b, 1); [void]$g.Children.Add($b)
        [void]$p.Children.Add($g)
    }
}
$script:UI.BtnBenchTudo.Add_Click({ Start-Bench $true $true $true })
$script:UI.BtnBenchCpu.Add_Click({ Start-Bench $true $false $false })
$script:UI.BtnBenchRam.Add_Click({ Start-Bench $false $true $false })
$script:UI.BtnBenchDisco.Add_Click({ Start-Bench $false $false $true })
