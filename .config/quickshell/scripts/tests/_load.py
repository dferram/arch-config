"""Load a hyphenated helper script, or one of .local/bin, as a module."""
import importlib.util
from importlib.machinery import SourceFileLoader
import sys
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parent.parent
REPO = SCRIPTS.parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(SCRIPTS))


def load(filename):
    name = filename.removesuffix(".py").replace("-", "_")
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / filename)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def load_bin(filename):
    path = str(REPO / ".local" / "bin" / filename)
    loader = SourceFileLoader(filename.replace("-", "_"), path)
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module
