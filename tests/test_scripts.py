"""Tests for PowerShell automation scripts — validate structure and syntax."""

import os
import re
import pytest

SCRIPTS_DIR = os.path.join(os.path.dirname(__file__), "..", "scripts")


def read_script(filename):
    """Read a PowerShell script file."""
    filepath = os.path.join(SCRIPTS_DIR, filename)
    with open(filepath, "r", encoding="utf-8") as f:
        return f.read()


SCRIPTS = [
    "Deploy-Infrastructure.ps1",
    "Monitor-Resources.ps1",
    "Manage-Compliance.ps1",
]


class TestPowerShellScripts:
    """Tests for PowerShell script structure and best practices."""

    @pytest.mark.parametrize("script_name", SCRIPTS)
    def test_script_exists(self, script_name):
        filepath = os.path.join(SCRIPTS_DIR, script_name)
        assert os.path.isfile(filepath), f"{script_name} must exist"

    @pytest.mark.parametrize("script_name", SCRIPTS)
    def test_script_has_help_block(self, script_name):
        content = read_script(script_name)
        assert "<#" in content and ".SYNOPSIS" in content, \
            f"{script_name} must have a PowerShell help block"

    @pytest.mark.parametrize("script_name", SCRIPTS)
    def test_script_has_parameters(self, script_name):
        content = read_script(script_name)
        assert "param(" in content, f"{script_name} must define parameters"

    @pytest.mark.parametrize("script_name", SCRIPTS)
    def test_script_has_error_action(self, script_name):
        content = read_script(script_name)
        assert "ErrorActionPreference" in content, \
            f"{script_name} must set ErrorActionPreference"

    @pytest.mark.parametrize("script_name", SCRIPTS)
    def test_script_no_hardcoded_secrets(self, script_name):
        content = read_script(script_name)
        # Check for common secret patterns
        secret_patterns = [
            r'password\s*=\s*["\'][^$]',
            r'secret\s*=\s*["\'][^$]',
            r'apikey\s*=\s*["\'][^$]',
            r'connectionstring\s*=\s*["\'][^$]',
        ]
        for pattern in secret_patterns:
            matches = re.findall(pattern, content, re.IGNORECASE)
            assert len(matches) == 0, \
                f"{script_name} may contain hardcoded secrets: {matches}"


class TestDeployScript:
    """Specific tests for Deploy-Infrastructure.ps1."""

    def test_has_resource_group_param(self):
        content = read_script("Deploy-Infrastructure.ps1")
        assert "ResourceGroup" in content

    def test_has_environment_validation(self):
        content = read_script("Deploy-Infrastructure.ps1")
        assert 'ValidateSet("dev", "staging", "production")' in content

    def test_has_validate_switch(self):
        content = read_script("Deploy-Infrastructure.ps1")
        assert "[switch]$Validate" in content

    def test_has_whatif(self):
        content = read_script("Deploy-Infrastructure.ps1")
        assert "-WhatIf" in content, "Deploy script must support WhatIf"


class TestComplianceScript:
    """Specific tests for Manage-Compliance.ps1."""

    def test_checks_keyvault_compliance(self):
        content = read_script("Manage-Compliance.ps1")
        assert "Test-KeyVaultCompliance" in content

    def test_checks_sql_compliance(self):
        content = read_script("Manage-Compliance.ps1")
        assert "Test-SqlCompliance" in content

    def test_has_severity_levels(self):
        content = read_script("Manage-Compliance.ps1")
        assert "HIGH" in content and "MEDIUM" in content


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
