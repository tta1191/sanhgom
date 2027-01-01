# Hướng dẫn cập nhật web Sành Gốm

Web được **tạo tự động** từ dữ liệu. Không sửa tay `index.html`, `san-pham/`, `danh-muc/`, `cam-nang/`, `sitemap.xml`, `js/du-lieu.js` vì các file này sẽ bị ghi đè mỗi lần chạy lệnh tạo trang.

## 1. Thêm / sửa sản phẩm

1. Chép ảnh gốc (chụp điện thoại cũng được, không cần thu nhỏ) vào thư mục `anh-san-pham/`.
   Đặt tên file không dấu, ví dụ `bo-am-chen-men-lam-hoa-sen.jpg`.
2. Mở `du-lieu/san-pham.json`, chép một khối sản phẩm có sẵn rồi sửa:

| Trường | Ý nghĩa |
|---|---|
| `id` | Mã riêng, không trùng (p9, p10…) |
| `slug` | Đường dẫn trang, chữ thường không dấu, nối bằng `-` → `sanhgom.com/san-pham/<slug>/` |
| `ten` | Tên sản phẩm |
| `ma` | Mã sản phẩm hiện trên web và trong tin nhắn Zalo/WhatsApp (SG01, SG02…) |
| `danhMuc` | Một trong: `bo-am-chen`, `am-tich`, `am-chen-kem-hu-tra`, `bo-tra-du-phu-kien` |
| `hoaTiet` | Họa tiết, dùng cho bộ lọc. Viết giống hệt các mẫu cùng loại, ví dụ `Phong cảnh` |
| `giaTu` | Giá từ (số, không dấu chấm). Để `0` nếu muốn ghi "Liên hệ báo giá" |
| `giaTam` | `true` = giá mẫu, chưa phải giá thật. Nhập giá thật xong thì đổi thành `false` |
| `boGom` | Các món trong bộ, ví dụ `["1 ấm", "6 chén"]` |
| `luaChon` | Lựa chọn cho khách, ví dụ kiểu hũ trà. `anh` = số thứ tự ảnh sẽ hiện khi khách chọn. Không có thì để `[]` |
| `noiBat` | `true` = hiện ở mục "Sản phẩm nổi bật" trên trang chủ |
| `conHang` | `true` / `false` |
| `moTaNgan` | 1 câu giới thiệu (hiện cạnh giá và trên Google) |
| `moTa` | Các đoạn mô tả chi tiết |
| `thongSo` | Bảng thông số: `["Tên", "Giá trị"]`. Dòng để trống giá trị (`""`) sẽ không hiện trên web |
| `anh` | Danh sách ảnh; ảnh đầu tiên là ảnh chính. `alt` = mô tả ảnh cho Google |

3. Chạy lệnh tạo trang (mục 3).

## 2. Thêm bài cẩm nang

1. Thêm thông tin bài vào `du-lieu/cam-nang.json` (slug, tiêu đề, mô tả, ảnh, ngày `yyyy-mm-dd`, sản phẩm liên quan).
2. Viết nội dung vào `du-lieu/bai-viet/<slug>.html`, dùng `<h2>`, `<p>`, `<ul><li>`, `<blockquote>`.

## 3. Tạo lại trang web

Mở PowerShell tại thư mục `D:\Sanh Gom` và chạy:

```powershell
powershell -ExecutionPolicy Bypass -File tools\build.ps1
```

Script sẽ tự động:
- thu nhỏ ảnh
- tạo trang chủ, cửa hàng, trang từng sản phẩm, trang danh mục và cẩm nang
- cập nhật giá cho Google
- tạo lại sitemap

Nếu dữ liệu nhập sai, script sẽ báo dòng **LOI:** kèm nguyên nhân.

Xem thử trên máy: chạy `powershell -ExecutionPolicy Bypass -File tools\serve.ps1` rồi mở http://localhost:5577

## 4. Đưa web lên hosting

Chỉ cần tải lên các mục sau:

```
index.html   404.html   robots.txt   sitemap.xml
assets/   css/   js/   san-pham/   danh-muc/   cam-nang/
```

**Không** tải lên các mục sau:
- `anh-san-pham/`, `du-lieu/`, `mau/`, `tools/`, `.claude/`
- các file ảnh, video gốc nằm ngoài thư mục gốc (rất nặng)
