#!/usr/bin/env bash
set -euo pipefail

CONTENT_DIR="content"

write_page() {
  local file="$1"
  local title="$2"
  local weight="$3"
  local language="$4"

  mkdir -p "$(dirname "$file")"

  if [[ -e "$file" ]]; then
    echo "SKIP   $file"
    return
  fi

  local intro summary details outcomes notes

  if [[ "$language" == "en" ]]; then
    intro="Content to be completed."
    summary="Summary"
    details="Activities and Details"
    outcomes="Outcomes"
    notes="Notes"
  else
    intro="Nội dung sẽ được cập nhật."
    summary="Tổng quan"
    details="Hoạt động và Chi tiết"
    outcomes="Kết quả"
    notes="Ghi chú"
  fi

  cat >"$file" <<EOF
---
title: "$title"
weight: $weight
---

$intro

## $summary

<!-- TODO: Add a summary. -->

## $details

<!-- TODO: Add details. -->

## $outcomes

<!-- TODO: Add outcomes. -->

## $notes

<!-- TODO: Add references, screenshots, and additional notes. -->
EOF

  echo "CREATE $file"
}

write_pair() {
  local path="$1"
  local en_title="$2"
  local vi_title="$3"
  local weight="$4"

  write_page "${path}.en.md" "$en_title" "$weight" en
  write_page "${path}.vi.md" "$vi_title" "$weight" vi
}

write_worklog_page() {
  local file="$1"
  local title="$2"
  local weight="$3"
  local language="$4"

  mkdir -p "$(dirname "$file")"

  if [[ -e "$file" ]]; then
    echo "SKIP   $file"
    return
  fi

  local intro summary details outcomes notes
  local date_header weekday_header tasks_header references_header
  local monday tuesday wednesday thursday friday

  if [[ "$language" == "en" ]]; then
    intro="Weekly worklog and activity record."
    summary="Summary"
    details="Activities and Details"
    outcomes="Outcomes"
    notes="Notes"

    date_header="Date (MM/DD)"
    weekday_header="Weekday"
    tasks_header="Tasks"
    references_header="References"

    monday="Mon"
    tuesday="Tue"
    wednesday="Wed"
    thursday="Thu"
    friday="Fri"
  else
    intro="Nhật ký công việc và hoạt động hằng tuần."
    summary="Tổng quan"
    details="Hoạt động và Chi tiết"
    outcomes="Kết quả"
    notes="Ghi chú"

    date_header="Ngày (MM/DD)"
    weekday_header="Thứ"
    tasks_header="Công việc"
    references_header="Tài liệu tham khảo"

    monday="Thứ Hai"
    tuesday="Thứ Ba"
    wednesday="Thứ Tư"
    thursday="Thứ Năm"
    friday="Thứ Sáu"
  fi

  cat >"$file" <<EOF
---
title: "$title"
weight: $weight
---

$intro

## $summary

<!-- TODO: Add a weekly summary. -->

## $details

| $date_header | $weekday_header | $tasks_header | $references_header |
|---|---|---|---|
| | $monday | | |
| | $tuesday | | |
| | $wednesday | | |
| | $thursday | | |
| | $friday | | |

## $outcomes

<!-- TODO: Summarize the week's outcomes. -->

## $notes

<!-- TODO: Add additional notes and references. -->
EOF

  echo "CREATE $file"
}

write_worklog_pair() {
  local path="$1"
  local en_title="$2"
  local vi_title="$3"
  local weight="$4"

  write_worklog_page "${path}.en.md" "$en_title" "$weight" en
  write_worklog_page "${path}.vi.md" "$vi_title" "$weight" vi
}
write_section() {
  local path="$1"
  local en_title="$2"
  local vi_title="$3"
  local weight="$4"

  write_pair "${path}/_index" \
    "$en_title" "$vi_title" "$weight"
}

# Home
write_pair "${CONTENT_DIR}/_index" \
  "Internship Report" "Báo cáo thực tập" 0

# 1. Worklog
write_section "${CONTENT_DIR}/01-worklog" \
  "1. Worklog" "1. Nhật ký công việc" 1

for week in $(seq -w 1 12); do
  number=$((10#$week))

  write_worklog_pair \
    "${CONTENT_DIR}/01-worklog/${week}-week-${week}" \
    "1.${number} Week ${number}" \
    "1.${number} Tuần ${number}" \
    "$number"
done

# 2. Proposal
write_pair "${CONTENT_DIR}/02-proposal" \
  "2. Proposal" "2. Đề xuất dự án" 2

# 3. Events Participated
write_section "${CONTENT_DIR}/03-events" \
  "3. Events Participated" "3. Các sự kiện tham gia" 3

# 4. Workshop
write_section "${CONTENT_DIR}/04-workshop" \
  "4. Workshop" "4. Workshop" 4

write_section "${CONTENT_DIR}/04-workshop/01-overview" \
  "4.1 Overview" "4.1 Tổng quan" 1

write_section "${CONTENT_DIR}/04-workshop/02-prerequisites" \
  "4.2 Prerequisites" "4.2 Điều kiện tiên quyết" 2

write_section "${CONTENT_DIR}/04-workshop/03-frontend-setup" \
  "4.3 Frontend Setup" "4.3 Thiết lập Frontend" 3

write_section "${CONTENT_DIR}/04-workshop/04-backend-setup" \
  "4.4 Backend Setup" "4.4 Thiết lập Backend" 4

write_section "${CONTENT_DIR}/04-workshop/05-aws-services" \
  "4.5 AWS Services & Deployment" \
  "4.5 Dịch vụ và triển khai AWS" 5

write_section "${CONTENT_DIR}/04-workshop/06-cicd" \
  "4.6 CI/CD" "4.6 CI/CD" 6

write_section "${CONTENT_DIR}/04-workshop/07-cleanup" \
  "4.7 Cleanup" "4.7 Dọn dẹp tài nguyên" 7

# 5. Self-Evaluation
write_pair "${CONTENT_DIR}/05-evaluation" \
  "5. Self-Evaluation" "5. Tự đánh giá" 5

# 6. Sharing & Feedback
write_pair "${CONTENT_DIR}/06-feedback" \
  "6. Sharing & Feedback" "6. Chia sẻ và phản hồi" 6

echo
echo "========================================"
echo " Bilingual report scaffolding completed"
echo "========================================"
