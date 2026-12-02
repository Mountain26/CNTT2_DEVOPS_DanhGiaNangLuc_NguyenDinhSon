# Bài làm DevOps – ShopLite

Họ tên: Nguyễn Đình Sơn
Mã sinh viên:
Lớp: K24-CNTT2
Repository: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon

## Pha 1 (không dùng AI) – tự đánh dấu phần đã push trước mốc 1

- [ ] 4.1.1 Git  - [ ] 4.1.2 Nginx  - [ ] 4.1.3 PostgreSQL
- [ ] 4.2.1 Dockerfile  - [ ] 4.2.2 docker-compose  - [ ] 4.2.3 CI

## Pha 2 (được dùng AI)

### Báo cáo sự cố hệ thống junior/

Các lỗi cấu hình ban đầu được xác định qua review mã nguồn và đối chiếu đề bài; không lưu log tái hiện độc lập cho từng lỗi trước khi sửa. Phần hiện tượng nêu lỗi dự kiến và nơi cần xem. Các kết quả kiểm thử thực tế sau sửa được ghi riêng bên dưới.

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Kiểm chứng bằng lệnh nào |
|---|---|---|---|---|
| 1 | PostgreSQL không khởi tạo được khi dùng `junior/.env.example`; kiểm tra `docker compose ... config` và `logs db`. | Compose đọc `POSTGRES_PASSWORD` nhưng tệp mẫu chỉ khai báo `DB_PASSWORD`. | Ánh xạ `POSTGRES_PASSWORD` của db và `DB_PASSWORD` của app từ cùng một khóa `DB_PASSWORD`; báo lỗi sớm nếu thiếu giá trị. | `docker compose -f junior/docker-compose.yml config --quiet`; kiểm tra db healthy và health của ứng dụng. |
| 2 | App không kết nối được PostgreSQL; xem `logs app`. | `DB_HOST=postgres` không trùng tên service `db`. | Dùng `DB_HOST=db`, `DB_PORT=5432`; giữ nguyên tên ba service. | `curl -f http://localhost:8080/actuator/health` có `components.db.status=UP`. |
| 3 | Nginx không đọc được cấu hình dạng `server { ... }`; xem `docker compose -f junior/docker-compose.yml logs proxy` và đường dẫn mount. | Mount tệp server vào `/etc/nginx/nginx.conf`, nơi cần cấu hình đầy đủ có khối `events` và `http`. | Mount vào `/etc/nginx/conf.d/default.conf`. | `docker compose -f junior/docker-compose.yml exec -T proxy nginx -t` phải báo syntax is ok và test is successful. |
| 4 | Nginx không phân giải được upstream `shop-app`; xem `docker compose -f junior/docker-compose.yml logs proxy` và đối chiếu tên service. | Không có service mang tên `shop-app`. | Đổi upstream thành `http://app:8080` và chờ app healthy trước khi khởi động proxy. | `curl -i http://localhost:8080/api/products` trả HTTP 200. |
| 5 | App có thể khởi động khi PostgreSQL chưa sẵn sàng trên volume mới; xem `docker compose -f junior/docker-compose.yml logs app`, `ps` và RestartCount. | `depends_on` dạng danh sách chỉ chờ container chạy, không chờ DB sẵn sàng; chưa có healthcheck db/app. | Thêm healthcheck db bằng pg_isready qua TCP, app bằng HTTP health; dùng `condition: service_healthy`. | `docker compose -f junior/docker-compose.yml up -d --build --wait --wait-timeout 150`; `docker inspect shoplite-km-db-1 shoplite-km-app-1 --format '{{.Name}} health={{.State.Health.Status}} restarts={{.RestartCount}}'` phải có db/app healthy, app restarts=0 ở lần dựng mới. |

#### Kiểm chứng thực tế trên máy làm bài

- Đã build image và khởi động project riêng `shoplite-phase2-check` trên volume mới, không dùng lại dữ liệu có sẵn.
- Cổng 8080 đang do `lms-fsb-local-api-1` sử dụng, nên kiểm thử với biến `PROXY_PORT=18091`; mặc định khi không đặt biến này vẫn là 8080 theo đề.
- `GET /api/products` qua proxy trả HTTP 200; `/actuator/health` có ứng dụng và PostgreSQL đều UP; `/api/version` trả `prod`.
- DB và app đều healthy; lần khởi động đầu app có RestartCount bằng 0; `nginx -t` thành công.
- Healthcheck DB dùng TCP `127.0.0.1`, tránh nhận nhầm PostgreSQL tạm thời chỉ mở Unix socket trong quá trình khởi tạo là DB đã sẵn sàng cho app.
- Đã tạo sản phẩm `phase2-persistence-check`, kiểm tra giữ dữ liệu sau `down` rồi `up` (không dùng `down -v`).

Lệnh nghiệm thu trên máy có cổng 8080 trống:

```sh
cp junior/.env.example junior/.env
docker compose -f junior/docker-compose.yml up -d --build --wait --wait-timeout 150
docker compose -f junior/docker-compose.yml ps
curl -f http://localhost:8080/api/products
curl -f http://localhost:8080/actuator/health
docker compose -f junior/docker-compose.yml exec -T proxy nginx -t
docker inspect shoplite-km-db-1 shoplite-km-app-1 --format '{{.Name}} health={{.State.Health.Status}} restarts={{.RestartCount}}'
```

Trên máy đang bận cổng 8080, dùng `PROXY_PORT=18091 docker compose ...` cho các lệnh Compose và đổi cổng curl tương ứng. Không commit tệp `junior/.env`.

### Pipeline phát hành (release.yml): lỗi đã sửa

Các lỗi ban đầu được phát hiện qua review, không có log tái hiện riêng từng lỗi. Những lần chạy CI/Release sau sửa có bằng chứng liên kết bên dưới. Các hàng 7–8 là bổ sung kiểm soát yêu cầu đề, không phải sự cố đã quan sát ở bản cũ.

| # | Hiện tượng (lỗi gì, xem ở đâu) | Nguyên nhân | Cách sửa | Lệnh kiểm chứng và kết quả cần đạt |
|---|---|---|---|---|
| 1 | Push tag release-* không kích hoạt workflow. Xem bộ lọc sự kiện trong release.yml và tab Actions. | Dùng `push.branches` thay vì `push.tags`. | Đổi sang `push.tags: ['release-*']`. | `git show release-2:.github/workflows/release.yml` có bộ lọc tags; `curl -fsS https://api.github.com/repos/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon/actions/runs/46795304444` cho thấy event push và conclusion success của run phát hành release-2. |
| 2 | Môi trường test dùng sai Java, có thể không đáp ứng toolchain dự án. Xem setup-java, Test và app/build.gradle. | Workflow cài Java 11, dự án yêu cầu Java 17. | Cài Temurin 17; thêm cache Gradle. | `java -version` trong runner phải là 17; `cd app && ./gradlew test` thành công. Bước setup-java và Test của Release đã success. |
| 3 | Bước Test không tìm thấy gradlew. Xem vị trí wrapper và log bước Test. | Chạy ở gốc repo, wrapper nằm trong app/. | Đặt `working-directory: app`. | `git ls-files app/gradlew`; `cd app && ./gradlew test` thành công; bước Test của Release đã success. |
| 4 | Build and push không tìm thấy Dockerfile. Xem context của action và vị trí Dockerfile. | Build context là gốc repo, Dockerfile nằm trong app/. | Dùng `context: ./app`. | `docker build -t shoplite-phase2-verify app` thành công; bước Build and push của Release đã success. |
| 5 | Push GHCR có thể bị từ chối quyền ghi package. Xem workflow permissions và log Login GHCR/Build and push. | Chưa khai báo packages: write; quyền mặc định phụ thuộc cấu hình repository. | Cấp `contents: read`, `packages: write`; login GHCR bằng GITHUB_TOKEN. | `git show release-2:.github/workflows/release.yml` có packages: write; `docker pull ghcr.io/mountain26/shoplite-km:release-2` thành công trên runner, xác nhận image đã được phát hành. |
| 6 | Image reference có thể bị từ chối vì owner Mountain26 chứa chữ hoa. Xem chuỗi tags và log Build and push. | Chèn trực tiếp github.repository_owner vào tên repository image. | Chuyển owner sang chữ thường bằng Bash. | `docker pull ghcr.io/mountain26/shoplite-km:release-2`; tên image hợp lệ và pull thành công trên runner. |
| 7 | Chưa kiểm tra tag có thuộc main theo đề. Xem workflow và quan hệ commit trong Git. | Không có bước kiểm tra tổ tiên commit/tag trước phát hành. | Checkout đầy đủ lịch sử; dùng git merge-base --is-ancestor trước test/build/push. | `git fetch origin main --tags`; `git merge-base --is-ancestor 'release-2^{commit}' origin/main` trả mã 0. Bước Verify release commit belongs to main đã success. |
| 8 | Push xanh chưa chứng minh người không đăng nhập pull được image hay app chạy được. Xem quyền package và kết quả chạy container. | Chưa có kiểm thử quyền truy cập ẩn danh và runtime sau phát hành. | Pull bằng Docker config trống, chạy profile local, chờ health UP và dọn container. | `docker --config "$(mktemp -d)" pull ghcr.io/mountain26/shoplite-km:release-2`; chạy image theo lệnh bên dưới và curl health. Bước Verify public image starts successfully đã success trên runner. |

Các lệnh trong báo cáo dùng cú pháp Linux/Codespaces. Lệnh kiểm chứng chỉ rõ cách kiểm tra lại, không có nghĩa mọi lệnh đều đã chạy nguyên văn trên máy local. Các kết quả đã thực hiện được ghi kèm môi trường và bằng chứng. Giữ nguyên tag release-2 đã push, không cần tạo/push lại tag để đọc báo cáo.

Pipeline test trước khi phát hành, gắn nhãn OCI liên kết source repository và commit, dùng cache Docker build giữa các lần chạy. Sau khi push, pipeline pull image bằng cấu hình Docker trống (không đăng nhập), chạy container với profile local và chờ health UP; thất bại ở bước này làm pipeline đỏ.

Image đã phát hành và kiểm thử đầy đủ: `ghcr.io/mountain26/shoplite-km:release-2`.

- Tag `release-2` trỏ vào commit `c20de69` trên main và đã push lên GitHub; giữ nguyên tag `release-1` của lần phát hành trước.
- CI: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon/actions/runs/46795297380 — success.
- Release: https://github.com/Mountain26/CNTT2_DEVOPS_DanhGiaNangLuc_NguyenDinhSon/actions/runs/46795304444 — success, gồm test, login GHCR, build, push và kiểm tra image công khai chạy thành công.
- GHCR manifest của tag trả HTTP 200 với token pull cấp cho client ẩn danh, không dùng tài khoản GitHub: image có thể truy cập công khai.
- Digest manifest: `sha256:3363040a4d4e501cf2681f4a28c20e7e8eeb862925966ddd105f8c193303e9b9`.
- Bước `Verify public image starts successfully` trên runner GitHub đã thành công: pull ẩn danh, chạy image với `SPRING_PROFILES_ACTIVE=local`, health có status UP, sau đó dọn container.
- Docker Desktop trên máy làm bài bị kẹt tải layer lớn qua proxy; thử tải trực tiếp cũng timeout. Vì vậy kiểm chứng chạy image GHCR được thực hiện trên runner GitHub, không ghi nhận nhầm lần pull local bị hủy là thành công. Kiểm thử hệ thống Compose nêu trên vẫn được thực hiện trực tiếp trên máy làm bài.

Lệnh chạy image phát hành:

```sh
docker run --rm -p 8080:8080 -e SPRING_PROFILES_ACTIVE=local ghcr.io/mountain26/shoplite-km:release-2
curl -f http://localhost:8080/actuator/health
```

### Nhật ký dùng AI

AI hỗ trợ trực tiếp đọc đề, sửa tệp và chạy công cụ theo yêu cầu triển khai Phase 2. Bảng này tóm tắt yêu cầu chung và các đầu việc phát sinh trong cùng quá trình; không trình bày chúng như nhiều lượt hỏi độc lập hoặc trích dẫn nguyên văn. Các quyết định dưới đây phản ánh cách xử lý thực tế trong bản cuối.

| # | Hỏi gì / đầu việc cần AI hỗ trợ | AI gợi ý hoặc thực hiện gì | Giữ gì và vì sao | Điều chỉnh hoặc loại bỏ gì và vì sao |
|---|---|---|---|---|
| 1 | Triển khai Phase 2 theo đề, trước hết sửa hệ thống junior/. | Đối chiếu biến môi trường, sửa DB_HOST, upstream Nginx và đường dẫn mount. | Giữ một khóa DB_PASSWORD dùng chung, tên service db/app/proxy và volume dữ liệu để bám đúng đề. | Loại bỏ các tham chiếu sai POSTGRES_PASSWORD ở phần nội suy, postgres và shop-app trong cấu hình cũ. Không đổi tên service để chạy theo cấu hình sai. Kiểm chứng bằng nginx -t và HTTP qua proxy. |
| 2 | Trong yêu cầu Phase 2: app chỉ chạy khi DB thực sự sẵn sàng, không restart ở lần dựng mới. | Thêm healthcheck db/app, depends_on service_healthy; ban đầu pg_isready chưa chỉ định TCP. | Giữ kiểm tra sẵn sàng và thứ tự db → app → proxy; lần dựng volume mới có db/app healthy, app restarts=0. | Điều chỉnh pg_isready thêm -h 127.0.0.1 để tránh nhận nhầm server tạm chỉ mở Unix socket; thêm timeout cho wget. Không dùng riêng restart policy thay cho chờ DB healthy. |
| 3 | Trong yêu cầu Phase 2: sửa pipeline phát hành theo tag release-*. | Sửa trigger, JDK 17, working-directory app, build context ./app, quyền package, tên image chữ thường và kiểm tra tag thuộc main. | Giữ các sửa đổi vì khớp cấu trúc repo và yêu cầu GHCR; CI/Release thực tế đã xanh. | Loại bỏ trigger branch release-* và tên image chứa chữ hoa trong cấu hình cũ. Không viết lại tag đã push; tạo release-2 khi bổ sung kiểm thử image. |
| 4 | Vấn đề phát sinh khi kiểm thử: cổng 8080 đang do LMS sử dụng. | Thêm PROXY_PORT với mặc định 8080; dùng 18091/18092 cho project kiểm thử. | Giữ khả năng đổi cổng thử để không ảnh hưởng ứng dụng đang chạy. | Chỉ đổi cổng lúc kiểm thử, giữ mặc định 8080 theo đề; không dừng LMS để lấy cổng. Dọn project và volume thử sau kiểm tra. |
| 5 | Vấn đề phát sinh: Docker Desktop bị kẹt tải layer lớn từ GHCR. | Thử pull bằng Docker config trống; sau đó thử tải blob trực tiếp và kiểm tra checksum. | Giữ việc xác minh truy cập ẩn danh qua manifest HTTP 200. | Dừng hướng tải local sau khi không tiến triển/timeout; không coi pull local là thành công. Dọn script tải thử, không đưa vào repo. |
| 6 | Hoàn tất yêu cầu chứng minh image phát hành công khai và chạy được. | Bổ sung Verify public image starts successfully trong pipeline: pull ẩn danh, chạy profile local, chờ health UP. | Giữ bước này để mỗi lần phát hành được kiểm chứng bằng image thật trên runner; release-2 đã success. | Bổ sung kiểm thử runtime thay vì chỉ kiểm tra manifest. Manifest HTTP 200 chưa đủ chứng minh ứng dụng khởi động thành công. |
| 7 | Bổ sung báo cáo sự cố và nhật ký AI theo yêu cầu đề. | Chuẩn hóa hai bảng sự cố thành hiện tượng/nơi xem, nguyên nhân, cách sửa, lệnh kiểm chứng; tách rõ giữ, điều chỉnh, loại bỏ. | Giữ kết quả có bằng chứng từ lần chạy local và GitHub Actions, kèm link run và digest để tra cứu. | Không thêm log lỗi, lượt hỏi hay kết quả kiểm chứng chưa diễn ra. Phân biệt nguyên nhân suy ra từ cấu hình với kết quả chạy sau sửa; không suy đoán thông tin cá nhân chưa được cung cấp. |
