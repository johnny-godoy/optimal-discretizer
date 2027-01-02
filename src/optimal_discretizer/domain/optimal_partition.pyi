# Types of the compiled kernel, which maturin builds from the Rust crate rust/binding.
import numpy as np
import numpy.typing as npt

def optimal_starts(
    sorted_values: npt.NDArray[np.float64],
    choices: npt.NDArray[np.uintp],
    starts: npt.NDArray[np.uintp],
) -> float: ...
