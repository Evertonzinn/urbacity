#!/usr/bin/env python3
"""Importação seletiva do Downtown City MegaKit para o Godot, sem dependências.

Os arquivos são copiados no layout original para preservar URIs relativas dos
arquivos glTF (binários, texturas). Nunca sobrescreve conteúdo divergente.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import shutil
import sys
from pathlib import Path
from urllib.parse import unquote, urlsplit

DEFAULT_SOURCE = Path("/home/bryan/Downloads/assets/Downtown City MegaKit[Standard]")
TARGET = Path(__file__).resolve().parents[1] / "assets" / "quaternius" / "downtown"

# Inventário confirmado do pacote Standard pelo proprietário do projeto.
# Os modelos de ruas ficam disponíveis para uma futura integração geométrica;
# neste marco apenas os três Building_* são usados na cena inicial.
SELECTED = (
    "Building_Small_1.gltf",
    "Building_Medium_2_001.gltf",
    "Building_Large_2.gltf",
    "Street_2Lane.gltf",
    "Street_4Lane.gltf",
    "Street_4WayIntersection.gltf",
    "Street_TIntersection.gltf",
    "Street_Curve_2Lane.gltf",
    "Sidewalk_Straight_3m.gltf",
    "Sidewalk_Corner_Flat_3m.gltf",
    "Decal_Crosswalk.gltf",
    "Decal_BrokenLine_Straight.gltf",
    "Prop_Bollard.gltf",
    "Prop_ManholeCover.gltf",
    "Prop_Planter_Single.gltf",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def relative_uri_path(model: Path, uri: str, source_root: Path) -> Path | None:
    if uri.startswith("data:"):
        return None
    parts = urlsplit(uri)
    if parts.scheme or parts.netloc or parts.query or parts.fragment:
        raise ValueError(f"URI externa/inesperada em {model.name}: {uri}")
    path = (model.parent / unquote(parts.path).replace("\\", "/")).resolve()
    if not path.is_relative_to(source_root):
        raise ValueError(f"Dependência fora do pacote: {uri}")
    if not path.is_file():
        raise FileNotFoundError(f"Dependência não encontrada: {path}")
    return path


def build_plan(source_root: Path) -> list[tuple[Path, Path]]:
    exports = source_root / "Exports" / "glTF (Godot)"
    if not exports.is_dir():
        raise FileNotFoundError(f"Diretório de exportação ausente: {exports}")
    chosen: set[Path] = set()
    for name in SELECTED:
        model = (exports / name).resolve()
        if not model.is_relative_to(source_root) or not model.is_file():
            raise FileNotFoundError(f"Modelo necessário não encontrado: {name}")
        chosen.add(model)
        data = json.loads(model.read_text(encoding="utf-8"))
        for section in ("buffers", "images"):
            for item in data.get(section, []):
                uri = item.get("uri")
                if uri:
                    dependency = relative_uri_path(model, uri, source_root)
                    if dependency is not None:
                        chosen.add(dependency)
    result = [(path, TARGET / path.relative_to(source_root)) for path in sorted(chosen)]
    for source, destination in result:
        if destination.exists() and sha256(source) != sha256(destination):
            raise FileExistsError(
                f"Arquivo local diferente: {destination}. "
                "Não foi realizada nenhuma sobrescrita."
            )
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description="Preparar assets glTF selecionados para URBARYS Godot.")
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    try:
        source_root = args.source.expanduser().resolve(strict=True)
        plan = build_plan(source_root)
    except (OSError, ValueError, json.JSONDecodeError) as error:
        print(f"ERRO: {error}", file=sys.stderr)
        return 1

    bytes_total = sum(src.stat().st_size for src, _ in plan)
    pending = [(src, dst) for src, dst in plan if not dst.exists()]
    print(f"Arquivos necessários: {len(plan)} ({bytes_total / 1024 / 1024:.1f} MiB)")
    print(f"Arquivos novos: {len(pending)}")
    for source, destination in pending:
        print(f"  + {destination.relative_to(TARGET)}")
        if not args.dry_run:
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, destination)
    if args.dry_run:
        print("Prévia concluída, nada copiado.")
    else:
        print("Cópia seletiva concluída. Importe os modelos no editor Godot antes de executar.")
        print("Os assets permanecem locais até um commit Git explícito.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
