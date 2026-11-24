#!/usr/bin/env bash
set -euo pipefail

mkdir -p content/worklog content/events content/workshop

write_page() {
  local file="$1"
  local title="$2"
  local weight="$3"
  local language="$4"

  if [[ -e "$file" ]]; then
    echo "SKIP  $file"
    return
  fi

  local intro
  local summary
  local details
  local outcomes
  local notes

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

# Home
write_pair "content/_index" \
  "Internship Report" "Báo cáo thực tập" 0

# 1. Worklog
write_pair "content/worklog/_index" \
  "1. Worklog" "1. Nhật ký công việc" 1

for week in $(seq -w 1 12); do
  number=$((10#$week))
  weight=$number
  write_pair "content/worklog/week-${week}" \
    "1.${number} Week ${number}" \
    "1.${number} Tuần ${number}" \
    "$weight"
done

# 2. Proposal
write_pair "content/proposal" \
  "2. Proposal" "2. Đề xuất dự án" 2

# 3. Events Participated
write_pair "content/events/_index" \
  "3. Events Participated" "3. Các sự kiện tham gia" 3

# 4. Workshop
write_pair "content/workshop/_index" \
  "4. Workshop" "4. Workshop" 4

write_pair "content/workshop/overview" \
  "4.1 Overview" "4.1 Tổng quan" 1

write_pair "content/workshop/prerequisites" \
  "4.2 Prerequisites" "4.2 Điều kiện tiên quyết" 2

write_pair "content/workshop/frontend-setup" \
  "4.3 Frontend Setup" "4.3 Thiết lập Frontend" 3

write_pair "content/workshop/backend-setup" \
  "4.4 Backend Setup" "4.4 Thiết lập Backend" 4

write_pair "content/workshop/ecs-fargate" \
  "4.5 ECS Fargate" "4.5 ECS Fargate" 5

write_pair "content/workshop/cicd" \
  "4.6 CI/CD" "4.6 CI/CD" 6

write_pair "content/workshop/cleanup" \
  "4.7 Cleanup" "4.7 Dọn dẹp tài nguyên" 7

# 5. Self-Evaluation
write_pair "content/evaluation" \
  "5. Self-Evaluation" "5. Tự đánh giá" 5

# 6. Sharing & Feedback
write_pair "content/feedback" \
  "6. Sharing & Feedback" "6. Chia sẻ và phản hồi" 6

echo
echo "Report scaffolding completed."
