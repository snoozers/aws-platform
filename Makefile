# テンプレートの検査。手元には何も入れず、docker で動かす（CI も同じコマンドを使う）。
# 版を上げるときは、cfn-lint は PyPI の版、checkov はタグと digest を書き換える（README の「ツールの版」）。
CFN_LINT_VERSION := 1.64.0
PYTHON_IMAGE := python:3.13-slim
CHECKOV_IMAGE := bridgecrew/checkov:3.4.14@sha256:3f1d4443b31f76a125764803a786f1370a0fe84627d531e8890b7b5d35f73511

GITLEAKS_IMAGE := zricethezav/gitleaks:v8.30.1@sha256:c00b6bd0aeb3071cbcb79009cb16a60dd9e0a7c60e2be9ab65d25e6bc8abbb7f

.PHONY: lint cfn-lint checkov secrets

## lint: cfn-lint と checkov でテンプレートを検査する
lint: cfn-lint checkov

cfn-lint:
	docker run --rm -v "$(CURDIR):/src:ro" -w /src $(PYTHON_IMAGE) sh -c \
		'pip install -q --disable-pip-version-check --root-user-action=ignore cfn-lint==$(CFN_LINT_VERSION) && cfn-lint "templates/**/*.yaml"'

checkov:
	docker run --rm -v "$(CURDIR):/src:ro" -w /src $(CHECKOV_IMAGE) -d /src/templates --config-file /src/.checkov.yaml

## secrets: 全コミットの履歴から、鍵やトークンを探す
# git worktree の中では .git がファイルなので動かない。普通に clone したリポジトリで流す。
secrets:
	docker run --rm -v "$(CURDIR):/src:ro" $(GITLEAKS_IMAGE) git --redact --no-banner /src
