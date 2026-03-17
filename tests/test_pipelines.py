"""Tests for Azure Pipeline YAML templates."""

import os
import yaml
import pytest

PIPELINE_DIR = os.path.join(os.path.dirname(__file__), "..", "pipelines")


def load_yaml(filename):
    """Load and parse a YAML pipeline file."""
    filepath = os.path.join(PIPELINE_DIR, filename)
    with open(filepath, "r", encoding="utf-8") as f:
        return yaml.safe_load(f)


class TestCIPipeline:
    """Tests for CI pipeline template."""

    @pytest.fixture
    def pipeline(self):
        return load_yaml("ci-pipeline.yml")

    def test_has_trigger(self, pipeline):
        assert "trigger" in pipeline, "CI pipeline must have a trigger"

    def test_trigger_includes_main(self, pipeline):
        branches = pipeline["trigger"]["branches"]["include"]
        assert "main" in branches, "Trigger must include main branch"

    def test_has_stages(self, pipeline):
        assert "stages" in pipeline, "CI pipeline must define stages"
        assert len(pipeline["stages"]) >= 2, "CI pipeline must have at least 2 stages"

    def test_build_stage_exists(self, pipeline):
        stage_names = [s["stage"] for s in pipeline["stages"]]
        assert "Build" in stage_names, "Must have a Build stage"

    def test_security_scan_stage_exists(self, pipeline):
        stage_names = [s["stage"] for s in pipeline["stages"]]
        assert "SecurityScan" in stage_names, "Must have a SecurityScan stage"

    def test_container_build_stage_exists(self, pipeline):
        stage_names = [s["stage"] for s in pipeline["stages"]]
        assert "ContainerBuild" in stage_names, "Must have a ContainerBuild stage"

    def test_security_depends_on_build(self, pipeline):
        security_stage = [s for s in pipeline["stages"] if s["stage"] == "SecurityScan"][0]
        assert security_stage.get("dependsOn") == "Build"


class TestCDPipeline:
    """Tests for CD pipeline template."""

    @pytest.fixture
    def pipeline(self):
        return load_yaml("cd-pipeline.yml")

    def test_has_stages(self, pipeline):
        assert "stages" in pipeline
        assert len(pipeline["stages"]) >= 3, "CD pipeline must have dev, staging, production stages"

    def test_stage_order(self, pipeline):
        stage_names = [s["stage"] for s in pipeline["stages"]]
        assert stage_names == ["DeployDev", "DeployStaging", "DeployProduction"]

    def test_production_depends_on_staging(self, pipeline):
        prod_stage = [s for s in pipeline["stages"] if s["stage"] == "DeployProduction"][0]
        assert prod_stage.get("dependsOn") == "DeployStaging"

    def test_production_uses_canary(self, pipeline):
        prod_stage = [s for s in pipeline["stages"] if s["stage"] == "DeployProduction"][0]
        jobs = prod_stage.get("jobs", [])
        assert len(jobs) > 0
        job = jobs[0]
        # The deployment job has strategy at top level
        strategy = job.get("strategy", {})
        if not strategy and isinstance(job.get("deployment"), dict):
            strategy = job["deployment"].get("strategy", {})
        assert "canary" in strategy, "Production must use canary deployment strategy"


class TestInfraPipeline:
    """Tests for infrastructure pipeline template."""

    @pytest.fixture
    def pipeline(self):
        return load_yaml("infra-pipeline.yml")

    def test_has_validate_stage(self, pipeline):
        stage_names = [s["stage"] for s in pipeline["stages"]]
        assert "Validate" in stage_names, "Must have a Validate stage"

    def test_deploy_depends_on_validate(self, pipeline):
        deploy_stage = [s for s in pipeline["stages"] if s["stage"] == "DeployInfra"][0]
        assert deploy_stage.get("dependsOn") == "Validate"

    def test_infra_path_trigger(self, pipeline):
        paths = pipeline["trigger"]["paths"]["include"]
        assert "infra/**" in paths


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
