# スタックのデプロイに必要な権限

使うリソースの種類ごとに、CloudFormation のスキーマ（`handlers.permissions`）が挙げている権限の一覧。デプロイは `owner` が行う（[deploy.md](deploy.md)）ので、ふだんは使わない。デプロイ用のロールを作るときに、ここから権限を決め、デプロイの前にロールの権限と照らし合わせる。

## 使い方

- 表は、ハンドラー（create / read / update / delete / list）ごとの権限。
- **変更セットの操作の権限も要る**: `cloudformation:CreateChangeSet` / `DescribeChangeSet` / `ExecuteChangeSet` / `DeleteChangeSet` / `DescribeStacks` / `DescribeStackEvents` と、スタックにタグを付ける `cloudformation:TagResource` / `UntagResource`。
- 削除のときも、ロールバックのときも同じ権限で動く。足りないとスタックが `UPDATE_ROLLBACK_FAILED` になる。
- `AWS::S3::Bucket` の一覧には、テンプレートで使わない機能（S3 Tables、メタデータのテーブル、レプリケーションなど）の権限も含まれる。ロールには、`create` / `update` のうちテンプレートが使うプロパティの分と、`read` / `delete` の全部を入れる。足りなければ、CloudFormation のエラーに出た操作を足す。
- `AWS::CloudTrail::Trail` の `iam:CreateServiceLinkedRole` と `organizations:*` は、組織の証跡（`org/trail.yaml`）のためのもの。`cloudtrail.yaml` では使わないが、ハンドラーが呼ぶので入れておく。

## 出どころ

| 種類 | スキーマ |
|---|---|
| `AWS::CloudTrail::Trail`、`AWS::S3::Bucket`、`AWS::S3::BucketPolicy` | [AWS のスキーマ](https://schema.cloudformation.ap-northeast-1.amazonaws.com/CloudformationSchema.zip)（2026-12-20 取得、ap-northeast-1） |
| そのほか | cfn-lint 1.64.0 に同梱のもの（2026-12-17 時点、ap-northeast-1） |

## 権限の一覧

### AWS::CloudTrail::Trail

| ハンドラー | 権限 |
|---|---|
| create | `CloudTrail:CreateTrail`, `CloudTrail:StartLogging`, `CloudTrail:AddTags`, `CloudTrail:PutEventSelectors`, `CloudTrail:PutInsightSelectors`, `CloudTrail:PutEventConfiguration`, `iam:GetRole`, `iam:PassRole`, `iam:CreateServiceLinkedRole`, `organizations:DescribeOrganization`, `organizations:ListAWSServiceAccessForOrganization` |
| read | `CloudTrail:GetTrail`, `CloudTrail:GetTrailStatus`, `CloudTrail:ListTags`, `CloudTrail:GetEventSelectors`, `CloudTrail:GetInsightSelectors`, `CloudTrail:GetEventConfiguration`, `CloudTrail:DescribeTrails` |
| update | `CloudTrail:UpdateTrail`, `CloudTrail:StartLogging`, `CloudTrail:StopLogging`, `CloudTrail:AddTags`, `CloudTrail:RemoveTags`, `CloudTrail:PutEventSelectors`, `CloudTrail:PutInsightSelectors`, `CloudTrail:PutEventConfiguration`, `iam:GetRole`, `iam:PassRole`, `iam:CreateServiceLinkedRole`, `organizations:DescribeOrganization`, `organizations:ListAWSServiceAccessForOrganization`, `CloudTrail:GetTrail`, `CloudTrail:DescribeTrails` |
| delete | `CloudTrail:DeleteTrail` |
| list | `CloudTrail:ListTrails`, `CloudTrail:GetTrail`, `CloudTrail:GetTrailStatus`, `CloudTrail:ListTags`, `CloudTrail:GetEventSelectors`, `CloudTrail:GetInsightSelectors`, `CloudTrail:DescribeTrails` |

### AWS::S3::Bucket

| ハンドラー | 権限 |
|---|---|
| create | `s3:CreateBucket`, `s3:PutBucketTagging`, `s3:TagResource`, `s3:PutBucketAbac`, `s3:PutBucketDefaultStorageClass`, `s3:PutAnalyticsConfiguration`, `s3:PutEncryptionConfiguration`, `s3:PutBucketCORS`, `s3:PutInventoryConfiguration`, `s3:PutLifecycleConfiguration`, `s3:PutMetricsConfiguration`, `s3:PutBucketNotification`, `s3:PutBucketReplication`, `s3:PutBucketWebsite`, `s3:PutAccelerateConfiguration`, `s3:PutBucketPublicAccessBlock`, `s3:PutReplicationConfiguration`, `s3:PutObjectAcl`, `s3:PutBucketObjectLockConfiguration`, `s3:GetBucketAcl`, `s3:ListBucket`, `iam:PassRole`, `s3:DeleteObject`, `s3:PutBucketLogging`, `s3:PutBucketVersioning`, `s3:PutObjectLockConfiguration`, `s3:PutBucketOwnershipControls`, `s3:PutIntelligentTieringConfiguration`, `s3:GetBucketMetadataTableConfiguration`, `s3:CreateBucketMetadataTableConfiguration`, `s3tables:CreateNamespace`, `s3tables:CreateTable`, `s3tables:CreateTableBucket`, `s3tables:GetTable`, `s3tables:PutTableBucketPolicy`, `s3tables:PutTableEncryption`, `s3tables:PutTablePolicy`, `s3tables:GetTableMetadataLocation`, `s3tables:UpdateTableMetadataLocation` |
| read | `s3:GetAccelerateConfiguration`, `s3:GetLifecycleConfiguration`, `s3:GetBucketPublicAccessBlock`, `s3:GetAnalyticsConfiguration`, `s3:GetBucketCORS`, `s3:GetEncryptionConfiguration`, `s3:GetInventoryConfiguration`, `s3:GetBucketLogging`, `s3:GetMetricsConfiguration`, `s3:GetBucketNotification`, `s3:GetBucketVersioning`, `s3:GetReplicationConfiguration`, `s3:GetBucketWebsite`, `s3:GetBucketObjectLockConfiguration`, `s3:GetBucketTagging`, `s3:ListTagsForResource`, `s3:GetBucketAbac`, `s3:GetBucketOwnershipControls`, `s3:GetIntelligentTieringConfiguration`, `s3:GetBucketMetadataTableConfiguration`, `s3:GetBucketDefaultStorageClass`, `s3:ListBucket` |
| update | `s3:PutBucketAcl`, `s3:PutBucketTagging`, `s3:TagResource`, `s3:UntagResource`, `s3:PutBucketAbac`, `s3:PutBucketDefaultStorageClass`, `s3:PutAnalyticsConfiguration`, `s3:PutEncryptionConfiguration`, `s3:PutBucketCORS`, `s3:PutInventoryConfiguration`, `s3:PutLifecycleConfiguration`, `s3:PutMetricsConfiguration`, `s3:PutBucketNotification`, `s3:PutBucketReplication`, `s3:PutBucketWebsite`, `s3:PutAccelerateConfiguration`, `s3:GetBucketMetadataTableConfiguration`, `s3:DeleteBucketMetadataTableConfiguration`, `s3:CreateBucketMetadataTableConfiguration`, `s3:UpdateBucketMetadataJournalTableConfiguration`, `s3:UpdateBucketMetadataInventoryTableConfiguration`, `s3:UpdateBucketMetadataAnnotationTableConfiguration`, `s3tables:CreateNamespace`, `s3tables:CreateTable`, `s3tables:CreateTableBucket`, `s3tables:GetTable`, `s3tables:PutTableBucketPolicy`, `s3tables:PutTableEncryption`, `s3tables:PutTablePolicy`, `s3tables:GetTableMetadataLocation`, `s3tables:UpdateTableMetadataLocation`, `s3:PutBucketPublicAccessBlock`, `s3:PutReplicationConfiguration`, `s3:PutBucketOwnershipControls`, `s3:PutIntelligentTieringConfiguration`, `s3:DeleteBucketWebsite`, `s3:PutBucketLogging`, `s3:PutBucketVersioning`, `s3:PutObjectLockConfiguration`, `s3:PutBucketObjectLockConfiguration`, `s3:DeleteBucketAnalyticsConfiguration`, `s3:DeleteBucketCors`, `s3:DeleteBucketMetricsConfiguration`, `s3:DeleteBucketEncryption`, `s3:DeleteBucketLifecycle`, `s3:DeleteBucketReplication`, `iam:PassRole`, `s3:ListBucket` |
| delete | `s3:DeleteBucket`, `s3:ListBucket` |
| list | `s3:ListAllMyBuckets` |

### AWS::S3::BucketPolicy

| ハンドラー | 権限 |
|---|---|
| create | `s3:GetBucketPolicy`, `s3:PutBucketPolicy` |
| read | `s3:GetBucketPolicy` |
| update | `s3:GetBucketPolicy`, `s3:PutBucketPolicy` |
| delete | `s3:GetBucketPolicy`, `s3:DeleteBucketPolicy` |
| list | `s3:GetBucketPolicy`, `s3:ListAllMyBuckets` |

### AWS::AccessAnalyzer::Analyzer

| ハンドラー | 権限 |
|---|---|
| create | `access-analyzer:CreateAnalyzer`, `access-analyzer:TagResource`, `iam:CreateServiceLinkedRole`, `organizations:ListAWSServiceAccessForOrganization`, `organizations:ListDelegatedAdministrators` |
| read | `access-analyzer:ListAnalyzers`, `access-analyzer:GetAnalyzer`, `access-analyzer:ListArchiveRules` |
| update | `access-analyzer:CreateArchiveRule`, `access-analyzer:DeleteArchiveRule`, `access-analyzer:ListAnalyzers`, `access-analyzer:TagResource`, `access-analyzer:UntagResource`, `access-analyzer:UpdateAnalyzer`, `access-analyzer:UpdateArchiveRule` |
| delete | `access-analyzer:DeleteAnalyzer` |
| list | `access-analyzer:ListAnalyzers` |

### AWS::Budgets::Budget

| ハンドラー | 権限 |
|---|---|
| create | `budgets:ModifyBudget`, `budgets:TagResource`, `budgets:ViewBudget`, `billing:GetBillingViewData`, `budgets:ListTagsForResource` |
| read | `budgets:ViewBudget`, `billing:GetBillingViewData`, `budgets:ListTagsForResource` |
| update | `budgets:ModifyBudget`, `budgets:TagResource`, `budgets:UntagResource`, `budgets:ListTagsForResource`, `budgets:ViewBudget`, `billing:GetBillingViewData` |
| delete | `budgets:ModifyBudget` |
| list | `budgets:ViewBudget`, `billing:GetBillingViewData` |

### AWS::Budgets::BudgetsAction

| ハンドラー | 権限 |
|---|---|
| create | `budgets:CreateBudgetAction`, `iam:PassRole`, `budgets:TagResource` |
| read | `budgets:DescribeBudgetAction`, `budgets:ListTagsForResource` |
| update | `budgets:UpdateBudgetAction`, `iam:PassRole`, `budgets:TagResource`, `budgets:UntagResource`, `budgets:ListTagsForResource` |
| delete | `budgets:DeleteBudgetAction` |
| list | `budgets:DescribeBudgetActionsForAccount`, `budgets:DescribeBudgetActionsForBudget` |

### AWS::CloudWatch::Alarm

| ハンドラー | 権限 |
|---|---|
| create | `cloudwatch:PutMetricAlarm`, `cloudwatch:DescribeAlarms`, `cloudwatch:TagResource`, `cloudwatch:ListTagsForResource` |
| read | `cloudwatch:DescribeAlarms`, `cloudwatch:ListTagsForResource` |
| update | `cloudwatch:PutMetricAlarm`, `cloudwatch:DescribeAlarms`, `cloudwatch:TagResource`, `cloudwatch:UntagResource`, `cloudwatch:ListTagsForResource` |
| delete | `cloudwatch:DeleteAlarms`, `cloudwatch:DescribeAlarms` |
| list | `cloudwatch:DescribeAlarms` |

### AWS::Events::EventBusPolicy

| ハンドラー | 権限 |
|---|---|
| create | `events:DescribeEventBus`, `events:PutPermission` |
| read | `events:DescribeEventBus` |
| update | `events:DescribeEventBus`, `events:PutPermission` |
| delete | `events:DescribeEventBus`, `events:RemovePermission` |
| list | `events:DescribeEventBus` |

### AWS::Events::Rule

| ハンドラー | 権限 |
|---|---|
| create | `iam:PassRole`, `events:DescribeRule`, `events:PutRule`, `events:PutTargets`, `events:TagResource` |
| read | `iam:PassRole`, `events:DescribeRule`, `events:ListTargetsByRule`, `events:ListTagsForResource` |
| update | `iam:PassRole`, `events:DescribeRule`, `events:PutRule`, `events:RemoveTargets`, `events:PutTargets`, `events:UntagResource`, `events:TagResource` |
| delete | `iam:PassRole`, `events:DescribeRule`, `events:DeleteRule`, `events:RemoveTargets`, `events:ListTargetsByRule` |
| list | `events:ListRules` |

### AWS::IAM::OIDCProvider

| ハンドラー | 権限 |
|---|---|
| create | `iam:CreateOpenIDConnectProvider`, `iam:TagOpenIDConnectProvider`, `iam:GetOpenIDConnectProvider`, `sso:ListInstances` |
| read | `iam:GetOpenIDConnectProvider` |
| update | `iam:UpdateOpenIDConnectProviderThumbprint`, `iam:UpdateOpenIDConnectProvider`, `iam:RemoveClientIDFromOpenIDConnectProvider`, `iam:AddClientIDToOpenIDConnectProvider`, `iam:GetOpenIDConnectProvider`, `iam:TagOpenIDConnectProvider`, `iam:UntagOpenIDConnectProvider`, `iam:ListOpenIDConnectProviderTags`, `sso:ListInstances` |
| delete | `iam:DeleteOpenIDConnectProvider` |
| list | `iam:ListOpenIDConnectProviders`, `iam:GetOpenIDConnectProvider` |

### AWS::IAM::Role

| ハンドラー | 権限 |
|---|---|
| create | `iam:CreateRole`, `iam:PutRolePolicy`, `iam:AttachRolePolicy`, `iam:GetRolePolicy`, `iam:TagRole`, `iam:UntagRole`, `iam:GetRole` |
| read | `iam:GetRole`, `iam:ListAttachedRolePolicies`, `iam:ListRolePolicies`, `iam:GetRolePolicy` |
| update | `iam:UpdateRole`, `iam:UpdateRoleDescription`, `iam:UpdateAssumeRolePolicy`, `iam:DetachRolePolicy`, `iam:AttachRolePolicy`, `iam:DeleteRolePermissionsBoundary`, `iam:PutRolePermissionsBoundary`, `iam:DeleteRolePolicy`, `iam:PutRolePolicy`, `iam:TagRole`, `iam:UntagRole` |
| delete | `iam:DeleteRole`, `iam:DetachRolePolicy`, `iam:DeleteRolePolicy`, `iam:GetRole`, `iam:ListAttachedRolePolicies`, `iam:ListRolePolicies`, `iam:TagRole`, `iam:UntagRole` |
| list | `iam:ListRoles` |

### AWS::Organizations::Account

| ハンドラー | 権限 |
|---|---|
| create | `organizations:CreateAccount`, `organizations:DescribeCreateAccountStatus`, `organizations:MoveAccount`, `organizations:ListAccounts`, `organizations:ListParents`, `organizations:TagResource`, `organizations:DescribeAccount`, `organizations:ListTagsForResource` |
| read | `organizations:DescribeAccount`, `organizations:ListParents`, `organizations:ListTagsForResource` |
| update | `organizations:MoveAccount`, `organizations:TagResource`, `organizations:UntagResource`, `organizations:ListRoots`, `organizations:DescribeAccount`, `organizations:ListParents`, `organizations:ListTagsForResource` |
| delete | `organizations:CloseAccount` |
| list | `organizations:ListAccounts` |

### AWS::Organizations::OrganizationalUnit

| ハンドラー | 権限 |
|---|---|
| create | `organizations:CreateOrganizationalUnit`, `organizations:DescribeOrganizationalUnit`, `organizations:ListParents`, `organizations:ListOrganizationalUnitsForParent`, `organizations:ListTagsForResource`, `organizations:TagResource` |
| read | `organizations:DescribeOrganizationalUnit`, `organizations:ListParents`, `organizations:ListTagsForResource` |
| update | `organizations:DescribeOrganizationalUnit`, `organizations:ListParents`, `organizations:ListTagsForResource`, `organizations:TagResource`, `organizations:UntagResource`, `organizations:UpdateOrganizationalUnit` |
| delete | `organizations:DeleteOrganizationalUnit` |
| list | `organizations:ListOrganizationalUnitsForParent` |

### AWS::Organizations::Policy

| ハンドラー | 権限 |
|---|---|
| create | `organizations:CreatePolicy`, `organizations:DescribePolicy`, `organizations:AttachPolicy`, `organizations:ListPolicies`, `organizations:ListTagsForResource`, `organizations:ListTargetsForPolicy`, `organizations:TagResource` |
| read | `organizations:DescribePolicy`, `organizations:ListTargetsForPolicy`, `organizations:ListTagsForResource` |
| update | `organizations:AttachPolicy`, `organizations:DetachPolicy`, `organizations:UpdatePolicy`, `organizations:ListTagsForResource`, `organizations:ListTargetsForPolicy`, `organizations:TagResource`, `organizations:UntagResource`, `organizations:DescribePolicy` |
| delete | `organizations:ListTargetsForPolicy`, `organizations:DetachPolicy`, `organizations:DeletePolicy` |
| list | `organizations:ListPolicies` |

### AWS::SNS::Subscription

| ハンドラー | 権限 |
|---|---|
| create | `iam:GetRole`, `iam:PassRole`, `sns:Subscribe` |
| read | `sns:GetSubscriptionAttributes` |
| update | `iam:GetRole`, `iam:PassRole`, `sns:SetSubscriptionAttributes` |
| delete | `sns:Unsubscribe`, `sns:GetSubscriptionAttributes` |
| list | `sns:ListSubscriptions` |

### AWS::SNS::Topic

| ハンドラー | 権限 |
|---|---|
| create | `sns:CreateTopic`, `sns:TagResource`, `sns:Subscribe`, `sns:GetTopicAttributes`, `sns:PutDataProtectionPolicy`, `iam:GetRole`, `iam:PassRole` |
| read | `sns:GetTopicAttributes`, `sns:ListTagsForResource`, `sns:ListSubscriptionsByTopic`, `sns:GetDataProtectionPolicy` |
| update | `sns:SetTopicAttributes`, `sns:TagResource`, `sns:UntagResource`, `sns:Subscribe`, `sns:Unsubscribe`, `sns:GetTopicAttributes`, `sns:ListTagsForResource`, `sns:ListSubscriptionsByTopic`, `sns:GetDataProtectionPolicy`, `sns:PutDataProtectionPolicy`, `iam:GetRole`, `iam:PassRole` |
| delete | `sns:GetTopicAttributes`, `sns:DeleteTopic` |
| list | `sns:ListTopics` |

### AWS::SNS::TopicPolicy

| ハンドラー | 権限 |
|---|---|
| create | `sns:SetTopicAttributes` |
| update | `sns:SetTopicAttributes` |
| delete | `sns:SetTopicAttributes` |

### AWS::SSO::Assignment

| ハンドラー | 権限 |
|---|---|
| create | `sso:CreateAccountAssignment`, `sso:DescribeAccountAssignmentCreationStatus`, `sso:ListAccountAssignments`, `iam:GetSAMLProvider`, `iam:CreateSAMLProvider`, `iam:UpdateSAMLProvider`, `iam:AttachRolePolicy`, `iam:PutRolePolicy`, `iam:CreateRole`, `iam:ListRolePolicies` |
| read | `sso:ListAccountAssignments`, `iam:GetSAMLProvider`, `iam:ListRolePolicies` |
| delete | `sso:ListAccountAssignments`, `sso:DeleteAccountAssignment`, `sso:DescribeAccountAssignmentDeletionStatus`, `iam:GetSAMLProvider`, `iam:ListRolePolicies` |
| list | `sso:ListAccountAssignments`, `iam:ListRolePolicies` |

### AWS::SSO::PermissionSet

| ハンドラー | 権限 |
|---|---|
| create | `sso:CreatePermissionSet`, `sso:PutInlinePolicyToPermissionSet`, `sso:AttachManagedPolicyToPermissionSet`, `sso:AttachCustomerManagedPolicyReferenceToPermissionSet`, `sso:PutPermissionsBoundaryToPermissionSet`, `sso:TagResource`, `sso:DescribePermissionSet`, `sso:ListTagsForResource`, `sso:ListManagedPoliciesInPermissionSet`, `sso:ListCustomerManagedPolicyReferencesInPermissionSet`, `sso:GetInlinePolicyForPermissionSet`, `sso:GetPermissionsBoundaryForPermissionSet` |
| read | `sso:DescribePermissionSet`, `sso:ListTagsForResource`, `sso:ListManagedPoliciesInPermissionSet`, `sso:ListCustomerManagedPolicyReferencesInPermissionSet`, `sso:GetInlinePolicyForPermissionSet`, `sso:GetPermissionsBoundaryForPermissionSet` |
| update | `sso:UpdatePermissionSet`, `sso:TagResource`, `sso:UntagResource`, `sso:ListTagsForResource`, `sso:AttachManagedPolicyToPermissionSet`, `sso:AttachCustomerManagedPolicyReferenceToPermissionSet`, `sso:DetachManagedPolicyFromPermissionSet`, `sso:DetachCustomerManagedPolicyReferenceFromPermissionSet`, `sso:ListManagedPoliciesInPermissionSet`, `sso:ListCustomerManagedPolicyReferencesInPermissionSet`, `sso:PutInlinePolicyToPermissionSet`, `sso:GetPermissionsBoundaryForPermissionSet`, `sso:DeletePermissionsBoundaryFromPermissionSet`, `sso:PutPermissionsBoundaryToPermissionSet`, `sso:DeleteInlinePolicyFromPermissionSet`, `sso:ProvisionPermissionSet`, `sso:DescribePermissionSet`, `sso:GetInlinePolicyForPermissionSet`, `sso:DescribePermissionSetProvisioningStatus` |
| delete | `sso:DeletePermissionSet` |
| list | `sso:ListPermissionSets` |

### AWS::StepFunctions::StateMachine

| ハンドラー | 権限 |
|---|---|
| create | `states:CreateStateMachine`, `states:DescribeStateMachine`, `states:ListTagsForResource`, `states:TagResource`, `iam:PassRole`, `s3:GetObject`, `s3:GetObjectVersion`, `kms:DescribeKey`, `kms:GenerateDataKey` |
| read | `states:DescribeStateMachine`, `states:ListTagsForResource`, `kms:Decrypt` |
| update | `states:UpdateStateMachine`, `states:TagResource`, `states:UntagResource`, `states:ListTagsForResource`, `iam:PassRole`, `kms:DescribeKey`, `kms:GenerateDataKey`, `s3:GetObject`, `s3:GetObjectVersion` |
| delete | `states:DeleteStateMachine`, `states:DescribeStateMachine` |
| list | `states:ListStateMachines` |
