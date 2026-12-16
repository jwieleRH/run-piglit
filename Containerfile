FROM ghcr.io/qualcomm/cloud_ai_inference_ubuntu26:1.23.2.0 as builder

RUN apt-get update && apt-get install -y --no-install-recommends \
    bindgen \
    bison \
    clang-18 \
    cmake \
    flex \
    freeglut3-dev \
    g++ \
    glslang-tools \
    libclang1-18 libclang-18-dev \
    libclc-18 \
    libclc-18-dev \
    libegl1-mesa-dev \
    libgl1-mesa-dev \
    libllvmspirvlib18.1 libllvmspirvlib-18-dev \
    libudev-dev \
    libvulkan-dev \
    libwaffle-dev \
    libxcb-dri2-0-dev \
    libxkbcommon-dev \
    libxrender-dev \
    lld-18 \
    llvm-18 llvm-18-dev \
    llvm-spirv-18 \
    make \
    mesa-common-dev \
    meson ninja-build \
    ocl-icd-opencl-dev \
    pkg-config \
    python3-mako \
    python3-numpy \
    rustc \
    rustfmt \
    spirv-tools spirv-tools-dev \
    wayland-protocols \
    x11proto-gl-dev \
    && rm -rf /var/lib/apt/lists/*

# Build FlatBuffers 25.2.10 from source (Ubuntu 26.04 ships 23.5)
RUN curl -L https://github.com/google/flatbuffers/archive/v25.2.10.tar.gz -o flatbuffers.tar.gz && \
    tar xf flatbuffers.tar.gz && \
    cd flatbuffers-25.2.10 && \
    CC=clang-18 CXX=clang++-18 cmake -G "Unix Makefiles" -DCMAKE_BUILD_TYPE=Release -DFLATBUFFERS_BUILD_TESTS=OFF && \
    make -j$(nproc) && \
    make install && \
    cd .. && rm -rf flatbuffers-25.2.10 flatbuffers.tar.gz

# bindgen loads whichever libclang.so it finds first; libclang-dev (21.x)
# is also present, but mesa's build uses clang-18's headers, so pin it.
ENV LIBCLANG_PATH=/usr/lib/llvm-18/lib

# The OpenCL ICD loader only searches /etc/OpenCL/vendors by default, and
# ld.so doesn't search /usr/local/lib64 (only /usr/local/lib), so mesa's
# rusticl.icd and libRusticlOpenCL.so are invisible at runtime without these.
ENV OCL_ICD_VENDORS=/usr/local/etc/OpenCL/vendors
ENV LD_LIBRARY_PATH=/usr/local/lib64
ENV PYTHONPATH=/usr/lib/python3/dist-packages
ENV PATH=/usr/lib/llvm-18/bin:${PATH}

ENV RUSTICL_ENABLE=earthqaic


WORKDIR /

# Install and build mesa with earthqaic  
COPY mesa-earthqaic /mesa-earthqaic

RUN cd mesa-earthqaic && \
     env LLVM_CONFIG=llvm-config-18 CC=clang-18 CXX=clang++-18 \
     meson setup build --reconfigure \
     -Dgallium-drivers=earthqaic_experimental \
     -Dgallium-rusticl=true \
     -Dvulkan-drivers= \
     -Dplatforms= \
     -Dglx=disabled \
     -Degl=disabled
RUN cd mesa-earthqaic && ninja -C build/ &&  ninja -C build/ install

COPY piglit /piglit

RUN cd piglit && cmake -G Ninja \
     -DPIGLIT_BUILD_GL_TESTS=OFF \
     -DPIGLIT_BUILD_GLES1_TESTS=OFF \
     -DPIGLIT_BUILD_GLES2_TESTS=OFF \
     -DPIGLIT_BUILD_GLES3_TESTS=OFF \
     -DPIGLIT_BUILD_VK_TESTS=OFF \
     -DPIGLIT_BUILD_CL_TESTS=ON
RUN cd piglit && cmake --build . 

CMD ["bash"]

