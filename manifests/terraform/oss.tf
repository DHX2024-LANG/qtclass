# provider 数据桶：报名记录的持久介质，同时是内容事实源。按云分组：
#
#   course/  examples.json
#   learn/   cohorts.json（班级展示投影）
#   任务定义不在本桶，来自 qtcloud-crowd（单一事实源）
#
# 为什么必须有：FC 容器 /tmp 随实例回收即失，报名是业务数据，不能留在容器里
# （fc.tf 头注与 ROADMAP「自带存储」的落地）；内容同理不进镜像——改内容传 OSS 即生效。
#
# 数据形态：一条报名一个对象（见 src/provider/internal/store/ossstore.go）；
# 侧车文件键 = 分组/文件名（见 src/provider/internal/content/source.go 的 sidecarKeys），
# 与仓内 tests/fixtures/content/ 目录同构。
# 同人同班永远同一个对象 → 天然幂等，也没有整份 JSON 的读改写。
# 现网 /tmp 无存量数据（切换前经 /admin/enrollments 导出核对为 0 条），无迁移。

resource "alicloud_oss_bucket" "provider" {
  bucket        = "qtclass-provider"
  storage_class = "Standard"

  tags = {
    project     = var.project
    environment = var.environment
  }

  # 版本控制：误删/误写可回滚；报名只增，版本量增长很小，不开清理规则
  versioning {
    status = "Enabled"
  }

  # SSE-OSS：OSS 托管密钥、自动轮换、免费。对象含用户名等档案字段，兜底一层
  # （KMS 专属实例 2499 元/月起，当前阶段不引入，与 qtcloud-secret 同口径）
  server_side_encryption_rule {
    sse_algorithm = "AES256"
  }
}

# 阻止公共访问：数据桶不对公网开放
resource "alicloud_oss_bucket_public_access_block" "provider" {
  bucket              = alicloud_oss_bucket.provider.bucket
  block_public_access = true
}

# 三件套之一：显式私有
resource "alicloud_oss_bucket_acl" "provider" {
  bucket = alicloud_oss_bucket.provider.bucket
  acl    = "private"
}

# FC 角色最小权限：只读写本桶（ListObjects 要求桶级资源，其余给到对象级）
resource "alicloud_ram_policy" "fc_oss" {
  policy_name = "${local.app_name_prefix}-oss-provider"
  description = "qtclass provider 报名数据桶最小读写权限"

  policy_document = jsonencode({
    Version = "1"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "oss:GetObject",
          "oss:PutObject",
          "oss:DeleteObject",
          "oss:ListObjects",
          "oss:ListObjectVersions"
        ]
        Resource = [
          "acs:oss:*:*:${alicloud_oss_bucket.provider.bucket}",
          "acs:oss:*:*:${alicloud_oss_bucket.provider.bucket}/*"
        ]
      }
    ]
  })
}

resource "alicloud_ram_role_policy_attachment" "fc_oss" {
  policy_name = alicloud_ram_policy.fc_oss.policy_name
  policy_type = "Custom"
  role_name   = alicloud_ram_role.fc.role_name
}
