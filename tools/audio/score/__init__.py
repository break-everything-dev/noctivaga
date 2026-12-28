"""The score of Noctivaga, one module per part of the journey."""


def cues() -> dict:
    import importlib

    out = {}
    for m in ("light", "redoubt", "land", "below", "together", "mile", "road"):
        try:
            mod = importlib.import_module(f"score.{m}")
        except ModuleNotFoundError as e:
            if e.name != f"score.{m}":
                raise
            continue
        out |= {f.__name__: f for f in mod.CUES}
    return out
