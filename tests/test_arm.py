"""Tests for ARM/Bicep template validation."""

import json
import os
import pytest

ARM_DIR = os.path.join(os.path.dirname(__file__), "..", "infra", "arm")
BICEP_DIR = os.path.join(os.path.dirname(__file__), "..", "infra", "bicep")


def load_arm_template(filename):
    """Load and parse an ARM template JSON file."""
    filepath = os.path.join(ARM_DIR, filename)
    with open(filepath, "r", encoding="utf-8") as f:
        return json.load(f)


class TestARMTemplate:
    """Tests for ARM template structure and security configuration."""

    @pytest.fixture
    def template(self):
        return load_arm_template("main.json")

    def test_valid_schema(self, template):
        assert "$schema" in template
        assert "deploymentTemplate" in template["$schema"]

    def test_has_parameters(self, template):
        assert "parameters" in template
        assert len(template["parameters"]) > 0

    def test_environment_parameter_restricted(self, template):
        env_param = template["parameters"]["environment"]
        assert "allowedValues" in env_param
        assert set(env_param["allowedValues"]) == {"dev", "staging", "production"}

    def test_sql_password_is_secure(self, template):
        sql_pass = template["parameters"]["sqlAdminPassword"]
        assert sql_pass["type"] == "securestring", "SQL password must be securestring"

    def test_has_resources(self, template):
        assert "resources" in template
        assert len(template["resources"]) >= 5, "Template must provision at least 5 resources"

    def test_keyvault_has_soft_delete(self, template):
        kv_resources = [r for r in template["resources"]
                        if r["type"] == "Microsoft.KeyVault/vaults"]
        assert len(kv_resources) == 1
        kv = kv_resources[0]
        assert kv["properties"]["enableSoftDelete"] is True

    def test_keyvault_has_purge_protection(self, template):
        kv_resources = [r for r in template["resources"]
                        if r["type"] == "Microsoft.KeyVault/vaults"]
        kv = kv_resources[0]
        assert kv["properties"]["enablePurgeProtection"] is True

    def test_keyvault_network_deny(self, template):
        kv_resources = [r for r in template["resources"]
                        if r["type"] == "Microsoft.KeyVault/vaults"]
        kv = kv_resources[0]
        assert kv["properties"]["networkAcls"]["defaultAction"] == "Deny"

    def test_sql_server_tls_12(self, template):
        sql_resources = [r for r in template["resources"]
                         if r["type"] == "Microsoft.Sql/servers"]
        assert len(sql_resources) == 1
        sql = sql_resources[0]
        assert sql["properties"]["minimalTlsVersion"] == "1.2"

    def test_sql_server_public_access_disabled(self, template):
        sql_resources = [r for r in template["resources"]
                         if r["type"] == "Microsoft.Sql/servers"]
        sql = sql_resources[0]
        assert sql["properties"]["publicNetworkAccess"] == "Disabled"

    def test_app_service_https_only(self, template):
        app_resources = [r for r in template["resources"]
                         if r["type"] == "Microsoft.Web/sites"]
        assert len(app_resources) == 1
        app = app_resources[0]
        assert app["properties"]["httpsOnly"] is True

    def test_app_service_tls_12(self, template):
        app_resources = [r for r in template["resources"]
                         if r["type"] == "Microsoft.Web/sites"]
        app = app_resources[0]
        assert app["properties"]["siteConfig"]["minTlsVersion"] == "1.2"

    def test_nsg_exists(self, template):
        nsg_resources = [r for r in template["resources"]
                         if r["type"] == "Microsoft.Network/networkSecurityGroups"]
        assert len(nsg_resources) >= 1, "Must have at least one NSG"

    def test_has_outputs(self, template):
        assert "outputs" in template
        assert len(template["outputs"]) >= 2


class TestBicepTemplate:
    """Tests for Bicep template file existence and structure."""

    def test_main_bicep_exists(self):
        filepath = os.path.join(BICEP_DIR, "main.bicep")
        assert os.path.isfile(filepath), "main.bicep must exist"

    def test_main_bicep_has_content(self):
        filepath = os.path.join(BICEP_DIR, "main.bicep")
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()
        assert len(content) > 100, "main.bicep must have substantial content"
        assert "param" in content, "Bicep must define parameters"
        assert "resource" in content, "Bicep must define resources"

    def test_bicep_defines_aks(self):
        filepath = os.path.join(BICEP_DIR, "main.bicep")
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()
        assert "managedClusters" in content, "Bicep must define AKS cluster"

    def test_bicep_defines_keyvault(self):
        filepath = os.path.join(BICEP_DIR, "main.bicep")
        with open(filepath, "r", encoding="utf-8") as f:
            content = f.read()
        assert "KeyVault" in content, "Bicep must define Key Vault"


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
