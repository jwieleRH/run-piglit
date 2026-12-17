MESA_DIR = ../mesa-earthqaic
PIGLIT_DIR = ../piglit

build:
	rsync -av --exclude-from=.containerignore $(MESA_DIR) .
	rsync -av --exclude-from=.containerignore $(PIGLIT_DIR) .
	podman build --tag run-piglit --group-add=$$(getent group qaic | cut -d: -f3) .

run:
	mkdir -p results
	podman run --rm \
		--device=/dev/accel/accel0 \
		--security-opt=label=disable \
		--group-add=keep-groups \
		-v ./results:/results:Z \
		run-piglit \
		bash -c 'cd /piglit && ./piglit run cl /results/cl \
			-x "switch-case" \
			-x "vector-load-int4" \
			-x "vector-store-int4" \
			-x "run kernel with max work item sizes" \
			-x "gegl-fir-get-mean-component-1d-cl" \
			-x "gegl-rgb-gamma-u8-to-ragabaf" \
			-x "buffer flags" \
			&& ./piglit summary html /results/summary /results/cl'

test:
	mkdir -p results
	podman run --rm \
		--device=/dev/accel/accel0 \
		--security-opt=label=disable \
		--group-add=keep-groups \
		-v ./results:/results:Z \
		run-piglit \
		bash -c 'cd /piglit && env PYTHONPATH=/usr/lib/python3/dist-packages ./piglit run sanity /results/sanity'


clean:
	rm -rf mesa_earthqaic
	rm -rf piglit
