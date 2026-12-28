class Grass < Formula
  desc "Computational engine for raster, vector, and geospatial processing"
  homepage "https://grass.osgeo.org/"
  url "https://grass.osgeo.org/grass86/source/grass-8.6.0.tar.gz"
  sha256 "4af32c3542446282b2f8ba3b52b5822bd3ed9a0936d4b869afa57e44f0cee2dd"
  license "GPL-2.0-or-later"
  revision 3

  livecheck do
    url "https://github.com/OSGeo/grass.git"
    regex(/^v?(\d+\.\d+\.\d+)$/i)
  end

  depends_on "bison" => :build
  depends_on "cmake" => :build
  depends_on "flex" => :build
  depends_on "pkgconf" => :build
  depends_on "zensical" => :build

  depends_on "bzip2"
  depends_on "cairo"
  depends_on "fftw"
  depends_on "fontconfig"
  depends_on "freetype"
  depends_on "gdal"
  depends_on "geos"
  depends_on "gettext"
  depends_on "libpng"
  depends_on "libpq"
  depends_on "libsvm"
  depends_on "libtiff"
  depends_on "netcdf"
  depends_on "numpy"
  depends_on "openblas"
  depends_on "pdal"
  depends_on "proj"
  depends_on "python@3.15"
  depends_on "readline"
  depends_on "sqlite"
  depends_on "zlib"
  depends_on "zstd"

  on_macos do
    depends_on "libomp"
  end

  deny_network_access!

  def install
    # Fix documentation generation in headless builds.
    inreplace "man/CMakeLists.txt", "GUI_WXPYTHON", "$<TARGET_NAME_IF_EXISTS:GUI_WXPYTHON>"

    # Avoid embedding temporary build commands in generated Python bindings.
    inreplace "python/libgrass_interface_generator/ctypesgen/printer_python/defaultheader.py",
              "%(argv)s", "GRASS ctypes interface generator"

    # Resolve compilers at runtime for addon compilation.
    inreplace "python/grass/app/resource_paths.py" do |s|
      s.gsub! 'GRASS_VERSION = "@GRASS_VERSION_NUMBER@"',
              "from shutil import which\n\n" \
              'GRASS_VERSION = "@GRASS_VERSION_NUMBER@"'
      s.gsub! '"@CMAKE_C_COMPILER@"', 'which("cc") or "/usr/bin/cc"'
      s.gsub! '"@CMAKE_CXX_COMPILER@"', 'which("c++") or "/usr/bin/c++"'
    end

    python = Formula["python@3.15"]
    ENV.prepend_path "PATH", python.opt_libexec/"bin"

    args = %W[
      -DPython3_EXECUTABLE=#{python.opt_bin}/python3.15
      -DCBLAS_PKGCONFIG=openblas
      -DLAPACKE_PKGCONFIG=openblas

      -DWITH_BZLIB=ON
      -DWITH_CAIRO=ON
      -DWITH_CBLAS=ON
      -DWITH_DOCS=ON
      -DWITH_DOCS_SITE=ON
      -DWITH_FFTW=ON
      -DWITH_FHS=OFF
      -DWITH_FREETYPE=ON
      -DWITH_GEOS=ON
      -DWITH_GUI=OFF
      -DWITH_LAPACKE=ON
      -DWITH_LARGEFILES=ON
      -DWITH_LIBLAS=OFF
      -DWITH_LIBPNG=ON
      -DWITH_LIBSVM=ON
      -DWITH_MYSQL=OFF
      -DWITH_NETCDF=ON
      -DWITH_NLS=ON
      -DWITH_ODBC=OFF
      -DWITH_OPENGL=OFF
      -DWITH_OPENMP=ON
      -DWITH_PDAL=ON
      -DWITH_POSTGRES=ON
      -DWITH_READLINE=ON
      -DWITH_SQLITE=ON
      -DWITH_TIFF=ON
      -DWITH_X11=OFF
      -DWITH_ZSTD=ON
    ]

    if OS.mac?
      libomp = Formula["libomp"]

      args += [
        "-DOpenMP_C_FLAGS=-Xpreprocessor -fopenmp",
        "-DOpenMP_CXX_FLAGS=-Xpreprocessor -fopenmp",
        "-DOpenMP_C_LIB_NAMES=omp",
        "-DOpenMP_CXX_LIB_NAMES=omp",
        "-DOpenMP_omp_LIBRARY=#{libomp.opt_lib}/libomp.dylib",
        "-DOpenMP_C_INCLUDE_DIR=#{libomp.opt_include}",
        "-DOpenMP_CXX_INCLUDE_DIR=#{libomp.opt_include}",
      ]
    end

    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end

  test do
    (testpath/".grass8").mkpath
    ENV["GRASS_CONFIG_DIR"] = testpath/".grass8"
    ENV["LC_ALL"] = "C"

    assert_match version.to_s, shell_output("#{bin}/grass --version")

    output = shell_output(
      "#{bin}/grass --tmp-project EPSG:4326 --exec g.proj -p",
    )
    assert_match "WGS 84", output

    (testpath/"test.py").write <<~PYTHON
      import grass.script as gs
      import numpy as np
      from grass.script import array as garray

      # Raster calculation and statistics.
      gs.run_command("g.region", n=10, s=0, e=10, w=0, res=1)
      gs.run_command(
          "r.mapcalc", expression="sample = row() + col()"
      )

      stats = gs.parse_command("r.univar", flags="g", map="sample")
      assert int(stats["n"]) == 100
      assert float(stats["min"]) == 2
      assert float(stats["max"]) == 20
      assert float(stats["mean"]) == 11

      # NumPy integration.
      data = garray.array(mapname="sample")
      assert data.shape == (10, 10)
      assert np.isclose(data.mean(), 11)

      # Raster-to-vector conversion and topology.
      gs.run_command(
          "r.to.vect", input="sample", output="points", type="point"
      )
      topology = gs.parse_command("v.info", flags="t", map="points")
      assert int(topology["points"]) == 100

      # GDAL GeoTIFF round trip.
      gs.run_command(
          "r.out.gdal", input="sample", output="sample.tif",
          format="GTiff"
      )
      gs.run_command(
          "r.in.gdal", input="sample.tif", output="imported"
      )
      imported = garray.array(mapname="imported")
      np.testing.assert_array_equal(data, imported)

      # Three-dimensional raster and NetCDF export.
      gs.run_command(
          "g.region", b=0, t=2, res3=1, tbres=1
      )
      gs.run_command(
          "r3.mapcalc", expression="volume = row() + col() + depth()"
      )
      gs.run_command(
          "r3.out.netcdf", input="volume", output="volume.nc"
      )

      print("GRASS integration test passed")
    PYTHON

    python = formula_opt_bin("python@3.15")/"python3.15"
    output = shell_output(
      "#{bin}/grass --tmp-project EPSG:3857 --exec #{python} #{testpath}/test.py",
    )

    assert_match "GRASS integration test passed", output
    assert_path_exists testpath/"sample.tif"
    assert_path_exists testpath/"volume.nc"

    output = shell_output("#{formula_opt_bin("netcdf")}/ncdump -h volume.nc")
    assert_match "dimensions:", output
    assert_match "variables:", output
  end
end
