# =====================================================================
#  Sành Gốm – script tạo trang web từ dữ liệu
#  Chạy:  powershell -ExecutionPolicy Bypass -File tools\build.ps1
#  Đọc:   du-lieu\san-pham.json, du-lieu\cam-nang.json, du-lieu\bai-viet\*.html,
#         mau\*.html, anh-san-pham\*
#  Tạo:   index.html, san-pham\, danh-muc\, cam-nang\, 404.html,
#         js\du-lieu.js, sitemap.xml, assets\img\sp\
# =====================================================================
$ErrorActionPreference = 'Stop'
$Root  = Split-Path -Parent $PSScriptRoot
$Site  = 'https://sanhgom.com'
$Shop  = 'Sành Gốm – Xưởng Gốm Bát Tràng'
$Utf8  = New-Object System.Text.UTF8Encoding($false)
$Today = (Get-Date).ToString('yyyy-MM-dd')
$Ver   = (Get-Date).ToString('yyMMddHHmm')
Add-Type -AssemblyName System.Drawing

# ---------- tiện ích ----------
function Read-Text([string]$rel) { [IO.File]::ReadAllText((Join-Path $Root $rel), [Text.Encoding]::UTF8) }
function Save-Text([string]$rel, [string]$text) {
  $full = Join-Path $Root $rel
  $dir = Split-Path -Parent $full
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [IO.File]::WriteAllText($full, $text, $Utf8)
  $script:PageCount++
}
function Enc($s) { [System.Net.WebUtility]::HtmlEncode([string]$s) }
function Vnd([long]$n) { $n.ToString('#,0', [Globalization.CultureInfo]::InvariantCulture).Replace(',', '.') + '₫' }
function Json($o) { ConvertTo-Json -InputObject $o -Depth 20 -Compress }
function Fail([string]$msg) { Write-Host "LOI: $msg" -ForegroundColor Red; exit 1 }
function Date-Vn([string]$d) { ([datetime]::ParseExact($d, 'yyyy-MM-dd', $null)).ToString('dd/MM/yyyy') }

# ---------- ảnh ----------
$Jpeg = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
function Get-Size([string]$path) {
  $img = [Drawing.Image]::FromFile($path)
  try { return @($img.Width, $img.Height) } finally { $img.Dispose() }
}
function Resize-Jpeg([string]$src, [string]$dst, [int]$max) {
  if ((Test-Path -LiteralPath $dst) -and ((Get-Item -LiteralPath $dst).LastWriteTimeUtc -eq (Get-Item -LiteralPath $src).LastWriteTimeUtc)) {
    return Get-Size $dst
  }
  $img = [Drawing.Image]::FromFile($src)
  try {
    if ($img.PropertyIdList -contains 274) {
      switch ([int]$img.GetPropertyItem(274).Value[0]) {
        3 { $img.RotateFlip([Drawing.RotateFlipType]::Rotate180FlipNone) }
        6 { $img.RotateFlip([Drawing.RotateFlipType]::Rotate90FlipNone) }
        8 { $img.RotateFlip([Drawing.RotateFlipType]::Rotate270FlipNone) }
      }
    }
    $scale = [Math]::Min(1.0, $max / [double][Math]::Max($img.Width, $img.Height))
    $w = [int][Math]::Round($img.Width * $scale)
    $h = [int][Math]::Round($img.Height * $scale)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($img, 0, 0, $w, $h)
    $g.Dispose()
  } finally { $img.Dispose() }
  $dir = Split-Path -Parent $dst
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
  $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([Drawing.Imaging.Encoder]::Quality, [long]82)
  $bmp.Save($dst, $Jpeg, $ep)
  $bmp.Dispose()
  (Get-Item -LiteralPath $dst).LastWriteTimeUtc = (Get-Item -LiteralPath $src).LastWriteTimeUtc
  $script:ImgCount++
  return @($w, $h)
}

# ---------- đọc dữ liệu ----------
try { $data = ConvertFrom-Json (Read-Text 'du-lieu\san-pham.json') } catch { Fail "du-lieu\san-pham.json bi sai cu phap JSON: $($_.Exception.Message)" }
try { $postsRaw = ConvertFrom-Json (Read-Text 'du-lieu\cam-nang.json') } catch { Fail "du-lieu\cam-nang.json bi sai cu phap JSON: $($_.Exception.Message)" }
$cats  = @($data.danhMuc)
$posts = @($postsRaw | Sort-Object -Property ngay -Descending)

$catById = @{}
foreach ($c in $cats) { $catById[$c.id] = $c }

$script:ImgCount = 0
$script:PageCount = 0
$seenId = @{}; $seenSlug = @{}
$keepImg = @{}
$products = @()
foreach ($p in @($data.sanPham)) {
  if (-not $p.id -or -not $p.slug -or -not $p.ten) { Fail "Moi san pham can co id, slug, ten. Kiem tra: $($p | ConvertTo-Json -Compress)" }
  if ($seenId[$p.id]) { Fail "Trung id san pham: $($p.id)" }
  if ($seenSlug[$p.slug]) { Fail "Trung slug san pham: $($p.slug)" }
  if ($p.slug -notmatch '^[a-z0-9]+(-[a-z0-9]+)*$') { Fail "Slug chi duoc dung chu thuong khong dau, so va dau gach ngang: $($p.slug)" }
  if (-not $catById[$p.danhMuc]) { Fail "San pham $($p.id): danh muc '$($p.danhMuc)' khong ton tai" }
  if (-not @($p.anh).Count) { Fail "San pham $($p.id) chua co anh" }
  $seenId[$p.id] = 1; $seenSlug[$p.slug] = 1

  $imgs = @(); $i = 0
  foreach ($a in @($p.anh)) {
    $i++
    $src = Join-Path $Root ('anh-san-pham\' + $a.file)
    if (-not (Test-Path -LiteralPath $src)) { Fail "Khong tim thay anh: anh-san-pham\$($a.file) (san pham $($p.id))" }
    $base = "assets/img/sp/$($p.slug)-$i"
    $big   = Resize-Jpeg $src (Join-Path $Root "$base.jpg") 1200
    $small = Resize-Jpeg $src (Join-Path $Root "$base-nho.jpg") 640
    $keepImg["$($p.slug)-$i.jpg"] = 1; $keepImg["$($p.slug)-$i-nho.jpg"] = 1
    $alt = if ($a.alt) { $a.alt } else { $p.ten }
    $imgs += [pscustomobject]@{ url = "/$base.jpg"; w = $big[0]; h = $big[1]; thumb = "/$base-nho.jpg"; tw = $small[0]; th = $small[1]; alt = $alt }
  }
  $products += [pscustomobject]@{
    id = $p.id; slug = $p.slug; ten = $p.ten; cat = $catById[$p.danhMuc]
    ma = $(if ($p.ma) { [string]$p.ma } else { ([string]$p.id).ToUpper() }); hoaTiet = [string]$p.hoaTiet
    giaTam = [bool]$p.giaTam; boGom = @($p.boGom | Where-Object { $_ }); luaChon = @($p.luaChon | Where-Object { $_ })
    gia = [long]$p.giaTu; noiBat = [bool]$p.noiBat; conHang = ($p.conHang -ne $false)
    moTaNgan = [string]$p.moTaNgan; moTa = @($p.moTa); thongSo = @($p.thongSo | Where-Object { $_[1] })
    url = "/san-pham/$($p.slug)/"; imgs = $imgs
  }
}
$byId = @{}
foreach ($p in $products) { $byId[$p.id] = $p }

# ---------- khối HTML dùng chung ----------
$CartSvg = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M5 8h14l-1.2 12H6.2L5 8Z M9 8V6a3 3 0 0 1 6 0v2" fill="none" stroke="currentColor" stroke-width="1.7"/></svg>'
$NavItems = @(
  @{ key = 'home';    href = '/';            spy = 'trang-chu';  label = 'Trang chủ' },
  @{ key = 'shop';    href = '/san-pham/';   spy = 'san-pham';   label = 'Sản phẩm' },
  @{ key = 'cats';    href = '/#bo-suu-tap'; spy = 'bo-suu-tap'; label = 'Danh mục' },
  @{ key = 'story';   href = '/#cau-chuyen'; spy = 'cau-chuyen'; label = 'Câu chuyện' },
  @{ key = 'guide';   href = '/cam-nang/';   spy = 'cam-nang';   label = 'Cẩm nang' },
  @{ key = 'contact'; href = '/#lien-he';    spy = 'lien-he';    label = 'Liên hệ' }
)
$Header = Read-Text 'mau\dau-trang.html'
$Footer = (Read-Text 'mau\cuoi-trang.html').Replace('{{DANH_MUC_CHAN_TRANG}}',
  (($cats | ForEach-Object { "      <a href=""/danh-muc/$($_.id)/"">$(Enc $_.tenNgan)</a>" }) -join "`n"))
$Seller = [ordered]@{ '@type' = 'Organization'; name = $Shop; url = "$Site/" }

function Price-Html($p) {
  if ($p.gia -gt 0) { return "<p class=""price"">Giá từ <data value=""$($p.gia)"">$(Vnd $p.gia)</data></p>" }
  return '<p class="price">Liên hệ báo giá</p>'
}

function Card-Html($p) {
  $im = $p.imgs[0]
  $search = Enc "$($p.ten) $($p.cat.ten) $($p.cat.tenNgan) $($p.hoaTiet) $($p.ma)"
@"
        <article class="card" data-cat="$($p.cat.id)" data-id="$($p.id)" data-price="$($p.gia)" data-motif="$(Enc $p.hoaTiet)" data-search="$search">
          <div class="card-img"><a href="$($p.url)" tabindex="-1" aria-hidden="true"><img src="$($im.thumb)" width="$($im.tw)" height="$($im.th)" loading="lazy" alt="$(Enc $im.alt)"></a><button class="fav" type="button" data-id="$($p.id)" aria-label="Yêu thích: $(Enc $p.ten)">♡</button>$(if ($p.imgs.Count -gt 1) { "<span class=""card-n"">$($p.imgs.Count) ảnh</span>" })</div>
          <div class="card-body"><p class="code">Mã $(Enc $p.ma)</p><h3><a href="$($p.url)">$(Enc $p.ten)</a></h3>$(Price-Html $p)<button class="add" type="button" data-id="$($p.id)" aria-label="Thêm vào giỏ tư vấn: $(Enc $p.ten)">$CartSvg<span>Thêm vào giỏ</span></button></div>
        </article>
"@
}

function Crumbs($items) {
  $li = @(); $ld = @(); $n = 0
  foreach ($it in $items) {
    $n++
    if ($n -eq $items.Count) { $li += "<li aria-current=""page"">$(Enc $it.n)</li>" }
    else { $li += "<li><a href=""$($it.u)"">$(Enc $it.n)</a></li>" }
    $ld += [ordered]@{ '@type' = 'ListItem'; position = $n; name = $it.n; item = "$Site$($it.u)" }
  }
  return @{
    html = "<nav class=""crumbs"" aria-label=""Đường dẫn""><ol>$($li -join '')</ol></nav>"
    ld   = [ordered]@{ '@type' = 'BreadcrumbList'; itemListElement = $ld }
  }
}

function Render-Page {
  param([string]$Path, [string]$Title, [string]$Desc, [string]$Image, [string]$ImageAlt,
        [string]$OgType = 'website', $Ld, [string]$Nav, [string]$Main, [string]$Page = 'sub',
        [string]$HeadExtra = '', [string]$Robots = 'index, follow, max-image-preview:large')
  $canon = "$Site$Path"
  $navHtml = ($NavItems | ForEach-Object {
    $cls = if ($_.key -eq $Nav) { ' class="active" aria-current="page"' } else { '' }
    "        <li><a href=""$($_.href)"" data-spy=""$($_.spy)""$cls>$($_.label)</a></li>"
  }) -join "`n"
  $ldHtml = ''
  if ($Ld) { $ldHtml = "  <script type=""application/ld+json"">" + (Json ([ordered]@{ '@context' = 'https://schema.org'; '@graph' = @($Ld) })) + "</script>" }
@"
<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>$(Enc $Title)</title>
  <meta name="description" content="$(Enc $Desc)">
  <meta name="robots" content="$Robots">
  <link rel="canonical" href="$canon">
  <meta name="theme-color" content="#1c3326">
  <meta property="og:type" content="$OgType">
  <meta property="og:locale" content="vi_VN">
  <meta property="og:site_name" content="Sành Gốm Bát Tràng">
  <meta property="og:title" content="$(Enc $Title)">
  <meta property="og:description" content="$(Enc $Desc)">
  <meta property="og:url" content="$canon">
  <meta property="og:image" content="$Site$Image">
  <meta property="og:image:alt" content="$(Enc $ImageAlt)">
  <meta name="twitter:card" content="summary_large_image">
$HeadExtra
  <link rel="icon" href="/assets/favicon.svg" type="image/svg+xml">
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
  <link href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,400;0,500;0,600;1,400&family=Be+Vietnam+Pro:wght@300;400;500;600&display=swap" rel="stylesheet">
  <link rel="stylesheet" href="/css/style.css?v=$Ver">
$ldHtml
</head>
<body data-page="$Page">
$($Header.Replace('{{NAV}}', $navHtml))
  <main id="main">
$Main
  </main>

$($Footer.Replace('/js/main.js', "/js/main.js?v=$Ver").Replace('/js/du-lieu.js', "/js/du-lieu.js?v=$Ver"))
</body>
</html>
"@
}

function Product-Ld($p) {
  $o = [ordered]@{
    '@type' = 'Product'; '@id' = "$Site$($p.url)#product"; name = $p.ten; sku = $p.ma
    image = @($p.imgs | ForEach-Object { "$Site$($_.url)" })
    description = (@($p.moTaNgan) + $p.moTa) -join ' '
    brand = [ordered]@{ '@type' = 'Brand'; name = 'Sành Gốm' }
    category = $p.cat.ten; material = 'Gốm sứ Bát Tràng'; url = "$Site$($p.url)"
  }
  if ($p.gia -gt 0) {
    $o.offers = [ordered]@{
      '@type' = 'AggregateOffer'; lowPrice = $p.gia; priceCurrency = 'VND'
      availability = $(if ($p.conHang) { 'https://schema.org/InStock' } else { 'https://schema.org/OutOfStock' })
      url = "$Site$($p.url)"; seller = $Seller
    }
  }
  return $o
}

function ItemList-Ld($list, [string]$name) {
  $n = 0
  return [ordered]@{
    '@type' = 'ItemList'; name = $name
    itemListElement = @($list | ForEach-Object { $n++; [ordered]@{ '@type' = 'ListItem'; position = $n; url = "$Site$($_.url)"; name = $_.ten } })
  }
}

function Chips([string]$active) {
  $all = if ($active -eq '') { ' is-on" aria-current="page' } else { '' }
  $out = @("<a class=""chip$all"" href=""/san-pham/"">Tất cả <small>$($products.Count)</small></a>")
  foreach ($c in $cats) {
    $cnt = @($products | Where-Object { $_.cat.id -eq $c.id }).Count
    $on = if ($active -eq $c.id) { ' is-on" aria-current="page' } else { '' }
    $out += "<a class=""chip$on"" href=""/danh-muc/$($c.id)/"">$(Enc $c.tenNgan) <small>$cnt</small></a>"
  }
  return $out -join ''
}

function Shop-Main($crumbs, [string]$eyebrow, [string]$h1, [string]$lead, $list, [string]$active, [string]$extra) {
  $cards = ($list | ForEach-Object { Card-Html $_ }) -join "`n"
  $motifs = @($list | Where-Object { $_.hoaTiet } | Group-Object hoaTiet | Sort-Object Count -Descending)
  $motifHtml = ''
  if ($motifs.Count -gt 1) {
    $motifHtml = "<div class=""filters motifs"" role=""group"" aria-label=""Lọc theo họa tiết""><span>Họa tiết</span><button type=""button"" class=""chip is-on"" data-motif="""" aria-pressed=""true"">Tất cả</button>" +
      (($motifs | ForEach-Object { "<button type=""button"" class=""chip"" data-motif=""$(Enc $_.Name)"" aria-pressed=""false"">$(Enc $_.Name) <small>$($_.Count)</small></button>" }) -join '') + '</div>'
  }
@"
    <section class="page-hero">
      $($crumbs.html)
      <h1>$(Enc $h1)</h1>
      <p class="page-lead">$(Enc $lead)</p>
    </section>

    <section class="shop paper torn-top" aria-label="Danh sách sản phẩm">
      <div class="shop-bar">
        <label class="search">
          <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="7" fill="none" stroke="currentColor" stroke-width="1.6"/><path d="m20 20-4-4" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/></svg>
          <span class="sr-only">Tìm sản phẩm</span>
          <input type="search" id="shopSearch" placeholder="Tìm tên hoặc mã: ấm tích, hoa sen, SG04…" autocomplete="off">
        </label>
        <label class="sort">
          <span>Sắp xếp</span>
          <select id="shopSort">
            <option value="">Nổi bật</option>
            <option value="asc">Giá thấp → cao</option>
            <option value="desc">Giá cao → thấp</option>
            <option value="name">Tên A → Z</option>
          </select>
        </label>
      </div>
      <nav class="filters cat-chips" aria-label="Danh mục sản phẩm">$(Chips $active)</nav>
      $motifHtml
      <p class="shop-count" id="shopCount" aria-live="polite">$($list.Count) sản phẩm</p>
      <div class="grid" id="shopGrid">
$cards
      </div>
      <div class="shop-empty" id="shopEmpty" hidden>
        <p>Chưa tìm thấy mẫu phù hợp. Nhắn Sành Gốm để được gợi ý thêm mẫu tại xưởng nhé!</p>
        <a class="btn btn-green" href="https://zalo.me/0979788069" target="_blank" rel="noopener">Hỏi qua Zalo</a>
      </div>
    </section>
$extra
"@
}

# =====================================================================
#  1. Trang chủ
# =====================================================================
$featured = @($products | Where-Object { $_.noiBat })
if (-not $featured.Count) { $featured = @($products | Select-Object -First 8) }

$k = 0
$catHtml = ($cats | ForEach-Object {
  $k++
  $sz = Get-Size (Join-Path $Root $_.anh)
  "        <li><a href=""/danh-muc/$($_.id)/"">`n          <span class=""blob b$((($k - 1) % 4) + 1)""><img src=""/$($_.anh)"" width=""$($sz[0])"" height=""$($sz[1])"" loading=""lazy"" alt=""$(Enc $_.ten) Bát Tràng""></span>`n          <span class=""cat-name"">$(Enc $_.ten)</span></a></li>"
}) -join "`n"

$postLinks = ($posts | Select-Object -First 3 | ForEach-Object {
  "            <li><a href=""/cam-nang/$($_.slug)/"">$(Enc $_.tieuDe)</a></li>"
}) -join "`n"

$homeMain = (Read-Text 'mau\trang-chu.html').
  Replace('{{DANH_MUC}}', $catHtml).
  Replace('{{SAN_PHAM_NOI_BAT}}', (($featured | ForEach-Object { Card-Html $_ }) -join "`n")).
  Replace('{{BAI_VIET_MOI}}', $postLinks).
  Replace('{{LIEN_HE}}', (Read-Text 'mau\lien-he.html'))

$faq = @(
  @('Làm sao phân biệt gốm Bát Tràng thật?', 'Gốm Bát Tràng thật có cốt đất chắc, gõ nghe tiếng thanh, nét vẽ tay không đều tuyệt đối và thường có dấu ấn lò dưới đáy. Sản phẩm của Sành Gốm đều được đóng dấu nhà lò.'),
  @('Men lam, men hỏa biến và men rạn khác nhau thế nào?', 'Men lam là họa tiết vẽ bằng màu xanh cobalt dưới lớp men trong. Men hỏa biến đổi màu ngẫu nhiên trong lò nên mỗi chiếc là duy nhất. Men rạn có vân nứt li ti trên bề mặt, tạo vẻ cổ kính.'),
  @('Bộ ấm chén men lam có dùng pha trà nóng được không?', 'Được. Gốm được nung ở nhiệt độ cao nên chịu nhiệt tốt, phù hợp pha trà nóng hằng ngày. Nên tráng ấm bằng nước ấm trước khi rót nước sôi.'),
  @('Sành Gốm có giao hàng toàn quốc không?', 'Có. Sành Gốm giao hàng toàn quốc, sản phẩm được đóng gói kỹ để hạn chế va đập. Liên hệ 097 978 80 69 để được tư vấn.'),
  @('Tôi có thể đến xưởng xem hàng trực tiếp không?', 'Có. Xưởng ở SN 45, Thôn 1, Làng cổ Bát Tràng, Gia Lâm, Hà Nội. Bạn nên gọi trước để được đón tiếp chu đáo.')
)
$homeLd = @(
  [ordered]@{
    '@type' = @('Store', 'LocalBusiness'); '@id' = "$Site/#store"; name = $Shop; alternateName = 'Sành Gốm Bát Tràng'
    slogan = 'Gốm Cho Người Sành'
    description = 'Nhà lò sản xuất gốm sứ truyền thống tại Làng cổ Bát Tràng: bộ ấm chén, ấm tích, hũ trà vẽ tay.'
    url = "$Site/"; logo = "$Site/assets/logo/sanh-gom-do.png"; image = "$Site/assets/img/hero-bo-am-chen-bat-trang-ben-cay-bonsai.jpg"
    telephone = '+84979788069'; email = 'battrang@sanhgom.com'; priceRange = '₫₫'
    address = [ordered]@{ '@type' = 'PostalAddress'; streetAddress = 'SN 45, Thôn 1, Làng cổ Bát Tràng'; addressLocality = 'Bát Tràng, Gia Lâm'; addressRegion = 'Hà Nội'; addressCountry = 'VN' }
    openingHoursSpecification = [ordered]@{ '@type' = 'OpeningHoursSpecification'; dayOfWeek = @('Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'); opens = '00:00'; closes = '23:59' }
    sameAs = @('https://www.facebook.com/sanhgom.battrang')
  },
  [ordered]@{ '@type' = 'WebSite'; '@id' = "$Site/#website"; url = "$Site/"; name = 'Sành Gốm Bát Tràng'; inLanguage = 'vi-VN'; publisher = @{ '@id' = "$Site/#store" } },
  [ordered]@{ '@type' = 'FAQPage'; mainEntity = @($faq | ForEach-Object { [ordered]@{ '@type' = 'Question'; name = $_[0]; acceptedAnswer = [ordered]@{ '@type' = 'Answer'; text = $_[1] } } }) },
  (ItemList-Ld $featured 'Sản phẩm gốm Bát Tràng nổi bật')
)
$homeExtra = @"
  <meta name="keywords" content="gốm sứ Bát Tràng, gốm Bát Tràng, bộ ấm chén Bát Tràng, ấm tích Bát Tràng, men lam vẽ tay, men hỏa biến, hũ đựng trà, xưởng gốm Bát Tràng">
  <meta name="geo.region" content="VN-HN">
  <meta name="geo.placename" content="Bát Tràng, Gia Lâm, Hà Nội">
  <link rel="preload" as="image" href="/assets/img/hero-bo-am-chen-bat-trang-ben-cay-bonsai.jpg" fetchpriority="high">
"@
Save-Text 'index.html' (Render-Page -Path '/' -Page 'home' -Nav 'home' `
  -Title 'Gốm Sứ Bát Tràng Vẽ Tay Chính Gốc – Bộ Ấm Chén, Ấm Tích | Sành Gốm' `
  -Desc 'Sành Gốm – xưởng gốm Bát Tràng tại Làng cổ Bát Tràng, Gia Lâm, Hà Nội. Bộ ấm chén, ấm tích pha trà xanh, bộ kèm hũ trà, bộ trà đủ phụ kiện. Giá tại xưởng, giao toàn quốc. Gọi 097 978 80 69.' `
  -Image '/assets/img/hero-bo-am-chen-bat-trang-ben-cay-bonsai.jpg' -ImageAlt 'Bộ ấm chén gốm Bát Tràng vẽ tay bên cây bonsai' `
  -Ld $homeLd -HeadExtra $homeExtra -Main $homeMain)

# =====================================================================
#  2. Cửa hàng (tất cả sản phẩm)
# =====================================================================
$cr = Crumbs @(@{ n = 'Trang chủ'; u = '/' }, @{ n = 'Sản phẩm'; u = '/san-pham/' })
$catAbout = "    <section class=""cat-about"" aria-labelledby=""cat-about-title"">`n      <h2 id=""cat-about-title"">Danh mục sản phẩm Sành Gốm</h2>`n      <div class=""cat-about-grid"">`n" +
  (($cats | ForEach-Object { "        <article><h3><a href=""/danh-muc/$($_.id)/"">$(Enc $_.ten)</a></h3><p>$(Enc $_.moTa)</p></article>" }) -join "`n") +
  "`n      </div>`n    </section>"
Save-Text 'san-pham\index.html' (Render-Page -Path '/san-pham/' -Nav 'shop' -Page 'shop' `
  -Title 'Sản Phẩm Gốm Sứ Bát Tràng – Bộ Ấm Chén, Ấm Tích Vẽ Tay | Sành Gốm' `
  -Desc "Xem tất cả $($products.Count) mẫu đồ trà gốm sứ Bát Tràng tại xưởng Sành Gốm: bộ ấm chén, ấm tích pha trà xanh, bộ kèm hũ trà, bộ đủ phụ kiện. Giao toàn quốc." `
  -Image $products[0].imgs[0].url -ImageAlt $products[0].imgs[0].alt `
  -Ld @($cr.ld, (ItemList-Ld $products 'Sản phẩm gốm sứ Bát Tràng')) `
  -Main (Shop-Main $cr 'Cửa hàng' 'Sản phẩm gốm sứ Bát Tràng' 'Chọn mẫu bạn thích, thêm vào giỏ rồi gửi cho xưởng qua Zalo hoặc WhatsApp để được tư vấn.' $products '' $catAbout))

# =====================================================================
#  3. Trang danh mục
# =====================================================================
foreach ($c in $cats) {
  $list = @($products | Where-Object { $_.cat.id -eq $c.id })
  $cr = Crumbs @(@{ n = 'Trang chủ'; u = '/' }, @{ n = 'Sản phẩm'; u = '/san-pham/' }, @{ n = $c.ten; u = "/danh-muc/$($c.id)/" })
  $img = if ($list.Count) { $list[0].imgs[0] } else { [pscustomobject]@{ url = "/$($c.anh)"; alt = $c.ten } }
  Save-Text "danh-muc\$($c.id)\index.html" (Render-Page -Path "/danh-muc/$($c.id)/" -Nav 'shop' -Page 'shop' `
    -Title "$($c.ten) Bát Tràng – Giá Tại Xưởng | Sành Gốm" `
    -Desc "$($c.moTa) Xem $($list.Count) mẫu $($c.tenNgan.ToLower()) tại xưởng Sành Gốm, Làng cổ Bát Tràng." `
    -Image $img.url -ImageAlt $img.alt `
    -Ld @($cr.ld, (ItemList-Ld $list $c.ten)) `
    -Main (Shop-Main $cr 'Danh mục' $(if ($c.ten -match "Bát Tràng") { $c.ten } else { "$($c.ten) Bát Tràng" }) $c.moTa $list $c.id ''))
}

# =====================================================================
#  4. Trang chi tiết sản phẩm
# =====================================================================
foreach ($p in $products) {
  $cr = Crumbs @(@{ n = 'Trang chủ'; u = '/' }, @{ n = 'Sản phẩm'; u = '/san-pham/' }, @{ n = $p.cat.ten; u = "/danh-muc/$($p.cat.id)/" }, @{ n = $p.ten; u = $p.url })
  $main0 = $p.imgs[0]
  $many = $p.imgs.Count -gt 1
  $t = 0
  $thumbs = "<div class=""thumbs"" aria-label=""Ảnh sản phẩm"">" + (($p.imgs | ForEach-Object {
    $t++
    $on = if ($t -eq 1) { ' is-on' } else { '' }
    "<button type=""button"" class=""thumb$on"" data-src=""$($_.url)"" data-alt=""$(Enc $_.alt)"" aria-label=""Xem ảnh $t""><img src=""$($_.thumb)"" width=""$($_.tw)"" height=""$($_.th)"" loading=""lazy"" alt=""""></button>"
  }) -join '') + '</div>'
  $arrows = if ($many) { "<button class=""g-arrow g-prev"" type=""button"" data-g=""-1"" aria-label=""Ảnh trước"">←</button><button class=""g-arrow g-next"" type=""button"" data-g=""1"" aria-label=""Ảnh tiếp"">→</button><span class=""g-count"" id=""gCount"">1 / $($p.imgs.Count)</span>" } else { '' }
  $gom = ''
  if ($p.boGom.Count) { $gom = "<div class=""pd-set""><h2>Bộ sản phẩm gồm</h2><ul>" + (($p.boGom | ForEach-Object { "<li>$(Enc $_)</li>" }) -join '') + '</ul></div>' }
  $opt = ''; $oi = 0
  foreach ($lc in $p.luaChon) {
    $oi++; $vi = 0
    $opt += "<fieldset class=""pd-opt"" data-name=""$(Enc $lc.ten)""><legend>$(Enc $lc.ten)</legend>" + ((@($lc.giaTri) | ForEach-Object {
      $vi++
      $ck = if ($vi -eq 1) { ' checked' } else { '' }
      $di = if ($_.anh) { " data-img=""$($_.anh)""" } else { '' }
      "<label><input type=""radio"" name=""opt$oi"" value=""$(Enc $_.ten)""$di$ck><span>$(Enc $_.ten)</span></label>"
    }) -join '') + '</fieldset>'
  }
  $photos = ''
  if ($many) {
    $k = 0
    $photos = "    <section class=""pd-photos paper torn-top"" aria-labelledby=""photos-title"">`n      <h2 id=""photos-title"">Ảnh chi tiết</h2>`n      <div class=""photo-grid"">`n" + (($p.imgs | ForEach-Object {
      $cap = $_.alt -replace ('^' + [regex]::Escape($p.ten) + '\s*,\s*'), ''
      if ($cap) { $cap = $cap.Substring(0, 1).ToUpper() + $cap.Substring(1) }
      if ($k -gt 0) { "        <figure><button type=""button"" data-zoom=""$k"" aria-label=""Phóng to: $(Enc $cap)""><img src=""$($_.url)"" width=""$($_.w)"" height=""$($_.h)"" loading=""lazy"" alt=""$(Enc $_.alt)""></button><figcaption>$(Enc $cap)</figcaption></figure>" }
      $k++
    }) -join "`n") + "`n      </div>`n    </section>`n"
  }
  $priceBlock = if ($p.gia -gt 0) {
    "<p class=""pd-price"">Giá từ <data value=""$($p.gia)"">$(Vnd $p.gia)</data></p>`n          <p class=""pd-note"">Giá thay đổi theo lựa chọn và kích thước. Nhắn Sành Gốm để được báo giá chính xác.</p>"
  } else { '<p class="pd-price ask">Liên hệ báo giá</p>' }
  $stock = if ($p.conHang) { '<span class="stock in">Còn hàng</span>' } else { '<span class="stock out">Tạm hết – nhận đặt trước</span>' }
  $desc  = ($p.moTa | ForEach-Object { "        <p>$(Enc $_)</p>" }) -join "`n"
  $specs = ($p.thongSo | ForEach-Object { "          <tr><th scope=""row"">$(Enc $_[0])</th><td>$(Enc $_[1])</td></tr>" }) -join "`n"
  $related = @($products | Where-Object { $_.id -ne $p.id -and $_.cat.id -eq $p.cat.id }) + @($products | Where-Object { $_.id -ne $p.id -and $_.cat.id -ne $p.cat.id })
  $related = @($related | Select-Object -First 4)
  $relHtml = ($related | ForEach-Object { Card-Html $_ }) -join "`n"

  $main = @"
    <section class="pd paper" aria-labelledby="pd-title">
      $($cr.html)
      <div class="pd-grid">
        <div class="gallery">
          $thumbs
          <div class="gallery-main"><button type="button" class="g-open" id="gOpen" aria-label="Phóng to ảnh"><img id="galleryMain" src="$($main0.url)" width="$($main0.w)" height="$($main0.h)" alt="$(Enc $main0.alt)" fetchpriority="high"></button>$arrows</div>
        </div>
        <div class="pd-info">
          <a class="pd-cat" href="/danh-muc/$($p.cat.id)/">$(Enc $p.cat.ten)</a>
          <h1 id="pd-title">$(Enc $p.ten)</h1>
          <p class="pd-meta"><span class="code">Mã $(Enc $p.ma)</span>$stock</p>
          $priceBlock
          <p class="pd-lead">$(Enc $p.moTaNgan)</p>
          $gom
          $opt
          <div class="pd-buy">
            <div class="stepper">
              <button type="button" data-step="-1" aria-label="Giảm số lượng">−</button>
              <input id="qty" type="number" inputmode="numeric" min="1" max="99" value="1" aria-label="Số lượng">
              <button type="button" data-step="1" aria-label="Tăng số lượng">+</button>
            </div>
            <button class="add add-lg" type="button" data-id="$($p.id)" data-qty="#qty" data-label="Thêm vào giỏ tư vấn" data-label-in="Thêm tiếp vào giỏ">$CartSvg<span>Thêm vào giỏ tư vấn</span></button>
          </div>
          <div class="pd-ask">
            <span>Hỏi nhanh mẫu này qua</span>
            <button class="btn btn-green" type="button" data-ask="zalo" data-id="$($p.id)">Zalo</button>
            <button class="btn btn-outline" type="button" data-ask="wa" data-id="$($p.id)">WhatsApp</button>
            <a class="btn btn-outline" href="tel:0979788069">Gọi 097 978 80 69</a>
          </div>
          <ul class="pd-trust">
            <li>Gốm làm tại Làng cổ Bát Tràng</li>
            <li>Tư vấn trực tiếp từ xưởng</li>
            <li>Đóng gói kỹ, giao hàng toàn quốc</li>
            <li>Xem hàng trực tiếp tại xưởng</li>
          </ul>
        </div>
      </div>
    </section>

    <section class="pd-detail" aria-label="Thông tin chi tiết">
      <div class="pd-desc">
        <h2>Mô tả sản phẩm</h2>
$desc
      </div>
      <div class="pd-specs">
        <h2>Thông số</h2>
        <table>
$specs
        </table>
        <p class="pd-hand">Hàng gốm nung thủ công nên màu men và kích thước từng chiếc có thể chênh lệch đôi chút.</p>
      </div>
    </section>

$photos
    <section class="pd-again" aria-label="Hỏi mua sản phẩm">
      <p><strong>$(Enc $p.ten)</strong><span>Mã $(Enc $p.ma)</span></p>
      <div><button class="btn btn-main" type="button" data-ask="zalo" data-id="$($p.id)">Hỏi qua Zalo</button>
      <button class="btn btn-outline" type="button" data-ask="wa" data-id="$($p.id)">WhatsApp</button></div>
    </section>

    <section class="related paper" aria-labelledby="related-title">
      <h2 id="related-title">Có thể bạn cũng thích</h2>
      <div class="grid">
$relHtml
      </div>
      <p class="related-more"><a class="btn btn-outline" href="/danh-muc/$($p.cat.id)/">Xem thêm $(Enc $p.cat.ten.ToLower())</a></p>
    </section>
    <div class="buy-bar">
      <button class="add" type="button" data-id="$($p.id)" data-qty="#qty" data-label="Thêm vào giỏ" data-label-in="Thêm tiếp vào giỏ"><span>Thêm vào giỏ</span></button>
      <button type="button" data-ask="zalo" data-id="$($p.id)">Zalo</button>
      <a href="tel:0979788069">Gọi</a>
    </div>
    <dialog class="lightbox" id="lightbox" aria-label="Ảnh phóng to">
      <img id="lbImg" src="" alt="">
      <p id="lbCap"></p>
      <button class="lb-close" type="button" id="lbClose" aria-label="Đóng">×</button>
      <button class="g-arrow g-prev" type="button" data-lb="-1" aria-label="Ảnh trước">←</button>
      <button class="g-arrow g-next" type="button" data-lb="1" aria-label="Ảnh tiếp">→</button>
    </dialog>
"@
  $descMeta = "$($p.moTaNgan) "
  if ($p.gia -gt 0) { $descMeta += "Giá từ $(Vnd $p.gia). " }
  $descMeta += 'Gốm Bát Tràng chính gốc tại xưởng Sành Gốm, giao toàn quốc.'
  Save-Text "san-pham\$($p.slug)\index.html" (Render-Page -Path $p.url -Nav 'shop' -Page 'product' -OgType 'product' `
    -Title "$($p.ten) – Gốm Bát Tràng | Sành Gốm" -Desc $descMeta `
    -Image $main0.url -ImageAlt $main0.alt -Ld @($cr.ld, (Product-Ld $p)) -Main $main `
    -HeadExtra "  <link rel=""preload"" as=""image"" href=""$($main0.url)"" fetchpriority=""high"">")
}

# =====================================================================
#  5. Cẩm nang
# =====================================================================
$postCards = ($posts | ForEach-Object {
  $sz = Get-Size (Join-Path $Root $_.anh)
@"
        <article class="post-card">
          <a class="post-img" href="/cam-nang/$($_.slug)/" tabindex="-1" aria-hidden="true"><img src="/$($_.anh)" width="$($sz[0])" height="$($sz[1])" loading="lazy" alt="$(Enc $_.anhAlt)"></a>
          <div class="post-body">
            <time datetime="$($_.ngay)">$(Date-Vn $_.ngay)</time>
            <h2><a href="/cam-nang/$($_.slug)/">$(Enc $_.tieuDe)</a></h2>
            <p>$(Enc $_.moTa)</p>
            <a class="more" href="/cam-nang/$($_.slug)/" aria-label="Đọc tiếp: $(Enc $_.tieuDe)">Đọc tiếp</a>
          </div>
        </article>
"@
}) -join "`n"
$cr = Crumbs @(@{ n = 'Trang chủ'; u = '/' }, @{ n = 'Cẩm nang'; u = '/cam-nang/' })
$guideMain = @"
    <section class="page-hero">
      $($cr.html)
      <h1>Cẩm nang gốm Bát Tràng</h1>
      <p class="page-lead">Kinh nghiệm chọn mua, phân biệt và sử dụng gốm sứ Bát Tràng – chia sẻ từ những người thợ ở nhà lò Sành Gốm.</p>
    </section>
    <section class="posts paper torn-top" aria-label="Danh sách bài viết">
      <div class="post-grid">
$postCards
      </div>
    </section>
"@
$n = 0
$blogLd = [ordered]@{ '@type' = 'Blog'; name = 'Cẩm nang gốm Bát Tràng'; url = "$Site/cam-nang/"; inLanguage = 'vi-VN'
  blogPost = @($posts | ForEach-Object { [ordered]@{ '@type' = 'BlogPosting'; headline = $_.tieuDe; url = "$Site/cam-nang/$($_.slug)/"; datePublished = $_.ngay } }) }
Save-Text 'cam-nang\index.html' (Render-Page -Path '/cam-nang/' -Nav 'guide' -Page 'guide' `
  -Title 'Cẩm Nang Gốm Bát Tràng – Kinh Nghiệm Chọn & Dùng Ấm Chén | Sành Gốm' `
  -Desc 'Kinh nghiệm phân biệt gốm Bát Tràng thật, so sánh men lam, men rạn, men hỏa biến và cách chọn, dùng bộ ấm chén pha trà bền đẹp.' `
  -Image "/$($posts[0].anh)" -ImageAlt $posts[0].anhAlt -Ld @($cr.ld, $blogLd) -Main $guideMain)

foreach ($a in $posts) {
  $bodyPath = "du-lieu\bai-viet\$($a.slug).html"
  if (-not (Test-Path -LiteralPath (Join-Path $Root $bodyPath))) { Fail "Thieu noi dung bai viet: $bodyPath" }
  $body = Read-Text $bodyPath
  $sz = Get-Size (Join-Path $Root $a.anh)
  $cr = Crumbs @(@{ n = 'Trang chủ'; u = '/' }, @{ n = 'Cẩm nang'; u = '/cam-nang/' }, @{ n = $a.tieuDe; u = "/cam-nang/$($a.slug)/" })
  $rel = @(@($a.sanPhamLienQuan) | ForEach-Object { $byId[$_] } | Where-Object { $_ })
  $relHtml = ''
  if ($rel.Count) {
    $relHtml = "    <section class=""related paper"" aria-labelledby=""rel-title"">`n      <h2 id=""rel-title"">Sản phẩm gợi ý</h2>`n      <div class=""grid"">`n" + (($rel | ForEach-Object { Card-Html $_ }) -join "`n") + "`n      </div>`n    </section>"
  }
  $others = ($posts | Where-Object { $_.slug -ne $a.slug } | Select-Object -First 3 | ForEach-Object {
    "          <li><a href=""/cam-nang/$($_.slug)/"">$(Enc $_.tieuDe)</a></li>"
  }) -join "`n"
  $main = @"
    <section class="page-hero article-hero">
      $($cr.html)
      <h1>$(Enc $a.tieuDe)</h1>
      <p class="article-meta">Sành Gốm · <time datetime="$($a.ngay)">$(Date-Vn $a.ngay)</time></p>
    </section>

    <article class="article paper torn-top">
      <figure class="article-cover"><img src="/$($a.anh)" width="$($sz[0])" height="$($sz[1])" alt="$(Enc $a.anhAlt)" fetchpriority="high"></figure>
      <div class="prose">
        <p class="article-lead">$(Enc $a.moTa)</p>
$body
      </div>
      <aside class="article-cta">
        <h2>Cần tư vấn chọn gốm?</h2>
        <p>Thêm mẫu bạn thích vào giỏ và gửi cho Sành Gốm, hoặc nhắn trực tiếp – thợ ở xưởng sẽ tư vấn tận tình.</p>
        <div class="cta-btns">
          <a class="btn btn-main" href="https://zalo.me/0979788069" target="_blank" rel="noopener">Chat Zalo</a>
          <a class="btn btn-green" href="https://wa.me/84979788069" target="_blank" rel="noopener">WhatsApp</a>
          <a class="btn btn-outline" href="/san-pham/">Xem sản phẩm</a>
        </div>
      </aside>
    </article>

$relHtml

    <section class="more-posts" aria-labelledby="more-title">
      <h2 id="more-title">Bài viết khác</h2>
      <ul>
$others
      </ul>
      <a class="link-arrow" href="/cam-nang/">Tất cả cẩm nang</a>
    </section>
"@
  $artLd = [ordered]@{
    '@type' = 'Article'; headline = $a.tieuDe; description = $a.moTa; image = @("$Site/$($a.anh)")
    datePublished = $a.ngay; dateModified = $(if ($a.ngaySua) { $a.ngaySua } else { $a.ngay }); inLanguage = 'vi-VN'
    author = $Seller; publisher = [ordered]@{ '@type' = 'Organization'; name = $Shop; logo = [ordered]@{ '@type' = 'ImageObject'; url = "$Site/assets/logo/sanh-gom-do.png" } }
    mainEntityOfPage = "$Site/cam-nang/$($a.slug)/"
  }
  Save-Text "cam-nang\$($a.slug)\index.html" (Render-Page -Path "/cam-nang/$($a.slug)/" -Nav 'guide' -Page 'article' -OgType 'article' `
    -Title "$($a.tieuDe) | Sành Gốm" -Desc $a.moTa -Image "/$($a.anh)" -ImageAlt $a.anhAlt -Ld @($cr.ld, $artLd) -Main $main)
}

# =====================================================================
#  6. Trang 404
# =====================================================================
$nfMain = @"
    <section class="page-hero nf">
      <h1>Không tìm thấy trang</h1>
      <p class="page-lead">Trang bạn tìm có thể đã được đổi địa chỉ. Mời bạn xem các mẫu gốm đang có tại xưởng.</p>
      <p class="nf-btns"><a class="btn btn-main" href="/san-pham/">Xem sản phẩm</a> <a class="btn-link" href="/">Về trang chủ</a></p>
    </section>
"@
Save-Text '404.html' (Render-Page -Path '/404.html' -Nav '' -Robots 'noindex, follow' -Title 'Không tìm thấy trang | Sành Gốm' `
  -Desc 'Trang không tồn tại.' -Image '/assets/img/hero-bo-am-chen-bat-trang-ben-cay-bonsai.jpg' -ImageAlt 'Sành Gốm Bát Tràng' -Main $nfMain)

# =====================================================================
#  7. Dữ liệu cho giỏ hàng (js/du-lieu.js)
# =====================================================================
$jsMap = [ordered]@{}
foreach ($p in $products) { $jsMap[$p.id] = [ordered]@{ n = $p.ten; m = $p.ma; p = $p.gia; i = $p.imgs[0].thumb; u = $p.url } }
Save-Text 'js\du-lieu.js' ("/* Tự động tạo bởi tools/build.ps1 – không sửa tay */`nwindow.SG_PRODUCTS = " + (Json $jsMap) + ";`n")

# =====================================================================
#  8. sitemap.xml
# =====================================================================
function Url-Xml([string]$path, $imgs) {
  $x = "  <url>`n    <loc>$Site$path</loc>`n    <lastmod>$Today</lastmod>`n"
  foreach ($im in @($imgs)) { if ($im) { $x += "    <image:image><image:loc>$Site$($im)</image:loc></image:image>`n" } }
  return $x + "  </url>`n"
}
$sm = "<?xml version=""1.0"" encoding=""UTF-8""?>`n<urlset xmlns=""http://www.sitemaps.org/schemas/sitemap/0.9"" xmlns:image=""http://www.google.com/schemas/sitemap-image/1.1"">`n"
$sm += Url-Xml '/' @('/assets/img/hero-bo-am-chen-bat-trang-ben-cay-bonsai.jpg')
$sm += Url-Xml '/san-pham/' $null
foreach ($c in $cats) { $sm += Url-Xml "/danh-muc/$($c.id)/" $null }
foreach ($p in $products) { $sm += Url-Xml $p.url @($p.imgs | ForEach-Object { $_.url }) }
$sm += Url-Xml '/cam-nang/' $null
foreach ($a in $posts) { $sm += Url-Xml "/cam-nang/$($a.slug)/" @("/$($a.anh)") }
$sm += "</urlset>`n"
Save-Text 'sitemap.xml' $sm

# =====================================================================
#  9. Dọn trang / ảnh cũ của sản phẩm đã xóa
# =====================================================================
$removed = 0
function Remove-Stale([string]$dir, $keep) {
  $full = Join-Path $Root $dir
  if (-not (Test-Path -LiteralPath $full)) { return }
  Get-ChildItem -LiteralPath $full -Directory | Where-Object { -not $keep.ContainsKey($_.Name) } | ForEach-Object {
    Remove-Item -LiteralPath $_.FullName -Recurse -Force; $script:removed++
  }
}
$keepSp = @{}; foreach ($p in $products) { $keepSp[$p.slug] = 1 }
$keepDm = @{}; foreach ($c in $cats) { $keepDm[$c.id] = 1 }
$keepCn = @{}; foreach ($a in $posts) { $keepCn[$a.slug] = 1 }
Remove-Stale 'san-pham' $keepSp
Remove-Stale 'danh-muc' $keepDm
Remove-Stale 'cam-nang' $keepCn
$spDir = Join-Path $Root 'assets\img\sp'
Get-ChildItem -LiteralPath $spDir -File | Where-Object { -not $keepImg.ContainsKey($_.Name) } | ForEach-Object {
  Remove-Item -LiteralPath $_.FullName -Force; $script:removed++
}

Write-Host ("Xong! {0} san pham, {1} danh muc, {2} bai viet -> {3} trang, {4} anh moi xu ly, {5} muc cu da don." -f `
  $products.Count, $cats.Count, $posts.Count, $script:PageCount, $script:ImgCount, $script:removed) -ForegroundColor Green
$noPrice = @($products | Where-Object { $_.gia -le 0 } | ForEach-Object { $_.ma })
$tmpPrice = @($products | Where-Object { $_.gia -gt 0 -and $_.giaTam } | ForEach-Object { $_.ma })
if ($noPrice.Count)  { Write-Host "Chua co gia ($($noPrice.Count)): $($noPrice -join ', ')" -ForegroundColor Yellow }
if ($tmpPrice.Count) { Write-Host "Gia TAM, can sua truoc khi dua web len mang ($($tmpPrice.Count)): $($tmpPrice -join ', ')" -ForegroundColor Yellow }
