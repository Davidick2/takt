# Локальний сервер студії: віддає файли й приймає готові кадри. Слухає лише цей комп'ютер.
param([string]$root, [string]$data, [string]$out, [int]$port = 8791)
New-Item -ItemType Directory -Force $out | Out-Null
$l = New-Object Net.HttpListener; $l.Prefixes.Add("http://localhost:$port/"); $l.Start()
"listening $port"
$types = @{ '.html' = 'text/html; charset=utf-8'; '.js' = 'text/javascript; charset=utf-8' }
while ($l.IsListening) {
  $c = $l.GetContext(); $r = $c.Response
  try {
    $n = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath.TrimStart('/'))
    if ($n -notmatch '^[\w\-./]+$' -or $n -match '\.\.') { $r.StatusCode = 400 }
    elseif ($c.Request.HttpMethod -eq 'POST') {
      $f = Join-Path $out ([IO.Path]::GetFileName($n)); $s = [IO.File]::Create($f); $c.Request.InputStream.CopyTo($s); $s.Close()
    } else {
      $f = Join-Path $root $n; if ($n.StartsWith('data/')) { $f = Join-Path $data $n.Substring(5) }
      if (Test-Path $f -PathType Leaf) {
        $b = [IO.File]::ReadAllBytes($f); $t = $types[[IO.Path]::GetExtension($f)]; if ($t) { $r.ContentType = $t }
        $r.Headers['Cache-Control'] = 'no-store'; $r.OutputStream.Write($b, 0, $b.Length)
      } else { $r.StatusCode = 404 }
    }
  } catch { try { $r.StatusCode = 500 } catch {} }
  try { $r.Close() } catch {}
}
