#!/usr/bin/env python3
"""Equalize the current pane and its immediate neighbors on one axis."""

from __future__ import annotations

import re
import subprocess
import sys
from dataclasses import dataclass, field


CELL = re.compile(r"(\d+)x(\d+),(\d+),(\d+)(?:,(\d+))?")


@dataclass(eq=False)
class Cell:
    # Store half-open bounds along the resize axis and the fixed cross axis.
    start: int
    end: int
    cross: tuple[int, int]
    pane: str | None
    along: bool = False
    children: list[Cell] = field(default_factory=list)

    def path_to(self, pane):
        if self.pane == pane:
            return [self]
        for child in self.children:
            path = child.path_to(pane)
            if path:
                return [self, *path]
        return []

    def edge(self, leading):
        """Yield every cell whose edge moves with this side of the split."""
        yield self
        children = self.children
        if self.along:
            children = children[:1] if leading else children[-1:]
        for child in children:
            yield from child.edge(leading)

    def dump(self, x_split, order):
        origin = (self.start, self.cross[0])
        size = (self.end - self.start, self.cross[1] - self.cross[0])
        if not x_split:
            origin, size = origin[::-1], size[::-1]
        cell = f"{size[0]}x{size[1]},{origin[0]},{origin[1]}"
        if self.pane is not None:
            order.append(self.pane)
            return f"{cell},{self.pane[1:]}"
        left, right = "{}" if self.along == x_split else "[]"
        return cell + left + ",".join(c.dump(x_split, order) for c in self.children) + right


def parse_layout(layout, x_split):
    # Read tmux's actual split tree so two collinear but independent borders
    # stay independent and a shared border moves along its full length.
    pos = layout.index(",") + 1

    def parse_cell():
        nonlocal pos
        match = CELL.match(layout, pos)
        w, h, x, y = map(int, match.groups()[:4])
        pane = match[5]
        pos = match.end()
        if not x_split:
            w, h, x, y = h, w, y, x
        cell = Cell(x, x + w, (y, y + h), f"%{pane}" if pane is not None else None)
        if pane is None:
            cell.along = (layout[pos] == "{") == x_split
            while True:
                pos += 1  # Opening bracket or separator.
                cell.children.append(parse_cell())
                if layout[pos] != ",":
                    pos += 1  # Closing bracket.
                    break
        return cell

    return parse_cell()


def border(path, before):
    for parent, current in reversed(list(zip(path, path[1:]))):
        if parent.along:
            index = parent.children.index(current) - int(before)
            if 0 <= index < len(parent.children) - 1:
                return parent.children[index:index + 2]
    return None


def neighbor(pair, active, before):
    if pair is None:
        return None

    def overlap(pane):
        return min(active.cross[1], pane.cross[1]) - max(active.cross[0], pane.cross[0])

    # If several panes touch this side, use the one sharing the most edge.
    earlier, later = pair
    side = earlier if before else later
    cell = max((c for c in side.edge(not before) if c.pane), key=overlap)
    return cell if overlap(cell) > 0 else None


def equalize(root, pane):
    path = root.path_to(pane)
    active = path[-1]
    left, right = border(path, True), border(path, False)
    prev, next_ = neighbor(left, active, True), neighbor(right, active, False)

    def aligned_edges(peer):
        return sum(a == b for a, b in zip(peer.cross, active.cross))

    if prev and next_:
        prev_score, next_score = aligned_edges(prev), aligned_edges(next_)
        if prev_score > next_score:
            next_ = None
        elif next_score > prev_score:
            prev = None
    if not (prev or next_):
        return False

    start, end = (prev or active).start, (next_ or active).end
    count = 1 + bool(prev) + bool(next_)
    size, extra = divmod(end - start - (count - 1), count)
    selected = [pair for pair, peer in ((left, prev), (right, next_)) if peer]
    changed = False
    cut = start
    for i, (earlier, later) in enumerate(selected):
        cut += size + (i < extra)
        changed |= cut != earlier.end
        for cell in earlier.edge(False):
            cell.end = cut
        for cell in later.edge(True):
            cell.start = cut + 1
        cut += 1

    # A full shared edge can touch a tiny pane outside the selected row.
    # In that case leave the layout unchanged rather than collapsing a pane.
    def fits(cell):
        return cell.start < cell.end and all(map(fits, cell.children))

    return changed and fits(root)


def checksum(layout):
    value = 0
    for char in layout:
        value = (((value >> 1) | ((value & 1) << 15)) + ord(char)) & 0xffff
    return f"{value:04x},{layout}"


def run(pane, axis, socket):
    def tmux(*args):
        return subprocess.check_output(["tmux", "-S", socket, *args], text=True).splitlines()

    state, *order = tmux(
        "display-message", "-p", "-t", pane, "#{window_zoomed_flag} #{window_layout}", ";",
        "list-panes", "-t", pane, "-F", "#{pane_id}",
    )
    zoomed, layout = state.split()
    x_split = axis == "x"
    root = parse_layout(layout, x_split)
    if not equalize(root, pane):
        return

    desired = []
    args = ["select-layout", "-t", pane, checksum(root.dump(x_split, desired))]
    # tmux applies custom layouts in pane index order, ignoring the saved IDs.
    for i, wanted in enumerate(desired):
        if order[i] != wanted:
            j = order.index(wanted)
            args += [";", "swap-pane", "-d", "-s", order[i], "-t", wanted]
            order[i], order[j] = order[j], order[i]
    args += [";", "select-pane", "-t", pane]
    if zoomed == "1":
        args += [";", "resize-pane", "-Z", "-t", pane]
    tmux(*args)


if __name__ == "__main__":
    run(*sys.argv[1:])
