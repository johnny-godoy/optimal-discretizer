# Test data of semgrep/loops.yml: `ruleid` marks a line that the rule must match, and `ok` one that it must not.
def indexes_by_range_len(items, names):
    # ruleid: optimal-discretizer-no-range-len
    for index in range(len(items)):
        names.append(items[index])
    # ruleid: optimal-discretizer-no-range-len
    tail = [items[index] for index in range(1, len(items))]
    # ok: optimal-discretizer-no-range-len
    for position, item in enumerate(items):
        names.append((position, item))
    # ok: optimal-discretizer-no-range-len
    size_range = range(len(items) + 1)
    # ok: optimal-discretizer-no-range-len
    pairs = list(zip(items, names, strict=True))
    return tail, size_range, pairs


def loops_over_numpy(scores: np.ndarray, rows: list[float]):
    total = 0.0
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    for score in scores:
        total += score
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    for position, score in enumerate(scores):
        total += position * score
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    for step in np.linspace(0, 1, 5):
        total += step
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    for position in range(scores.shape[0]):
        total += position
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    for position in range(scores.size):
        total += position
    # ruleid: optimal-discretizer-numpy-loop-needs-reason
    doubled = [score * 2 for score in scores]
    # ok: optimal-discretizer-numpy-loop-needs-reason
    for row in rows:
        total += row
    # ok: optimal-discretizer-numpy-loop-needs-reason
    summed = np.sum(scores)
    # ok: optimal-discretizer-numpy-loop-needs-reason
    for score in scores:  # nosemgrep: optimal-discretizer-numpy-loop-needs-reason -- each step uses the total of the step before
        total = total * score
    return total, doubled, summed


def nested_loops(audiences, levels, rows, pairs, names):
    found = []
    # ruleid: optimal-discretizer-nested-loop-use-product
    for audience in audiences:
        for level in levels:
            found.append((audience, level))
    # ruleid: optimal-discretizer-nested-loop-use-product
    for name, _ in pairs:
        for level in levels:
            found.append((name, level))
    # ruleid: optimal-discretizer-nested-loop-use-product
    grid = [(audience, level) for audience in audiences for level in levels]
    # ruleid: optimal-discretizer-nested-loop-use-product
    flags = {audience: level for audience in audiences for level in levels if level}
    # ruleid: optimal-discretizer-nested-loop-use-product
    hits = any(audience == level for audience in audiences for level in (levels[0], levels[1]))
    # ok: optimal-discretizer-nested-loop-use-product
    for row in rows:
        for cell in row:
            found.append(cell)
    # ok: optimal-discretizer-nested-loop-use-product
    for name, row in pairs:
        for cell in row:
            found.append((name, cell))
    # ok: optimal-discretizer-nested-loop-use-product
    for directory in names:
        for path in (directory / "src").rglob("*.py"):
            found.append(path)
    # ok: optimal-discretizer-nested-loop-use-product
    for audience in audiences:
        found.append(audience)
        for level in levels:
            found.append(level)
    # ok: optimal-discretizer-nested-loop-use-product
    for audience in audiences:
        for level in levels:
            if level == audience:
                break
    # ok: optimal-discretizer-nested-loop-use-product
    cells = [cell for row in rows for cell in row]
    # ok: optimal-discretizer-nested-loop-use-product
    lengths = sum(len(cell) for row in rows for cell in row)
    # ok: optimal-discretizer-nested-loop-use-product
    paths = {path for directory in names for path in (directory / "src").rglob("*.py") if path}
    # ok: optimal-discretizer-nested-loop-use-product
    for audience, level in itertools.product(audiences, levels):
        found.append((audience, level))
    return found, grid, flags, hits, cells, lengths, paths


def shifted_slices(edges, weights):
    # ruleid: optimal-discretizer-pairwise-not-shifted-slice
    spans = list(zip(edges, edges[1:], weights, strict=False))
    # ruleid: optimal-discretizer-pairwise-not-shifted-slice
    widths = [right - left for left, right in zip(edges[:-1], edges[1:], strict=True)]
    # ok: optimal-discretizer-pairwise-not-shifted-slice
    paired = list(zip(itertools.pairwise(edges), weights, strict=True))
    # ok: optimal-discretizer-pairwise-not-shifted-slice
    tails = list(zip(edges[1:], weights[1:], strict=True))
    return spans, widths, paired, tails


def index_pairs(items, count):
    found = []
    # ruleid: optimal-discretizer-index-pairs-use-combinations
    for first in range(count):
        for second in range(first + 1, count):
            found.append((items[first], items[second]))
    # ruleid: optimal-discretizer-index-pairs-use-combinations
    pairs = [(first, second) for first in range(count) for second in range(first + 1, count)]
    # ok: optimal-discretizer-index-pairs-use-combinations
    for first, second in itertools.combinations(items, 2):
        found.append((first, second))
    return found, pairs


def chunks(items, size):
    found = []
    # ruleid: optimal-discretizer-chunks-use-batched
    for start in range(0, len(items), size):
        found.append(items[start : start + size])
    # ruleid: optimal-discretizer-chunks-use-batched
    parts = [items[start : start + size] for start in range(0, len(items), size)]
    # ok: optimal-discretizer-chunks-use-batched
    batches = list(itertools.batched(items, size))
    return found, parts, batches
