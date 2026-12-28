class Grass < Formula
  desc "Computational engine for raster, vector, and geospatial processing"
  homepage "https://grass.osgeo.org/"
  url "https://grass.osgeo.org/grass86/source/grass-8.6.0.tar.gz"
  sha256 "4af32c3542446282b2f8ba3b52b5822bd3ed9a0936d4b869afa57e44f0cee2dd"
  license "GPL-2.0-or-later"
  revision 4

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

  resource "python-dateutil" do
    url "https://files.pythonhosted.org/packages/66/c0/0c8b6ad9f17a802ee498c46e004a0eb49bc148f2fd230864601a86dcf6db/python-dateutil-2.9.0.post0.tar.gz"
    sha256 "37dd54208da7e1cd875388217d5e00ebd4179249f90fb72437e91a35459a0ad3"
  end

  resource "six" do
    url "https://files.pythonhosted.org/packages/94/e7/b2c673351809dca68a0e064b6af791aa332cf192da575fd474ed7d6f16a2/six-1.17.0.tar.gz"
    sha256 "ff70335d468e7eb6ec65b95b99d3a2836546063f63acc5171de367e834932a81"
  end

  resource "termcolor" do
    url "https://files.pythonhosted.org/packages/ec/5c/8e81131dd555c64be29dd764533d6ad6ea716416f0c8818bf11d2ab87516/termcolor-3.4.0.tar.gz"
    sha256 "06089fbd67abe6b4b3547771a2119880ddec0da03b2649c4462d2b9a94b05af5"
  end

  def install
    python = Formula["python@3.15"]
    python_executable = python.opt_bin/"python3.15"

    ENV.prepend_path "PATH", python.opt_libexec/"bin"

    # Fix documentation generation in headless builds.
    inreplace "man/CMakeLists.txt", "GUI_WXPYTHON",
              "$<TARGET_NAME_IF_EXISTS:GUI_WXPYTHON>"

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

    # Select the declared Python interpreter independently of the user's PATH.
    inreplace "lib/init/grass.py" do |s|
      s.gsub! "#!/usr/bin/env python3", "#!#{python_executable}"
      s.gsub! "    find_grass_python_package()", <<~PYTHON.chomp.prepend("    ")
        os.environ["PATH"] = "#{python.opt_libexec}/bin" + os.pathsep + os.environ.get("PATH", "")
            os.environ.setdefault("GRASS_PYTHON", sys.executable)
            find_grass_python_package()
      PYTHON
    end

    # Stage pure Python dependencies without invoking package build backends
    # or allowing pip to download additional dependencies.
    python_resources = buildpath/"python-resources"
    python_resources.mkpath

    licenses = pkgshare/"licenses"

    resource("python-dateutil").stage do
      python_resources.install "src/dateutil"
      licenses.install "LICENSE" => "python-dateutil.txt"
    end

    resource("six").stage do
      python_resources.install "six.py"
      licenses.install "LICENSE" => "six.txt"
    end

    resource("termcolor").stage do
      python_resources.install "src/termcolor"
      licenses.install "COPYING.txt" => "termcolor.txt"
    end

    # Make the Python dependencies available during documentation and
    # module metadata generation, as well as after installation.
    ENV.prepend_path "PYTHONPATH", python_resources

    # Generate the module search index even when wxGUI is disabled.
    File.open("CMakeLists.txt", "a") do |f|
      f.write <<~'CMAKE'

        if(NOT WITH_GUI)
          set(MODULE_XML_DIR "${OUTDIR}/${GRASS_INSTALL_GUIDIR}/wxpython/xml")

          add_custom_target(
            build_headless_module_index ALL
            COMMAND ${CMAKE_COMMAND} -E make_directory "${MODULE_XML_DIR}"
            COMMAND ${grass_env_command} ${Python3_EXECUTABLE}
                    build_modules_xml.py > "${MODULE_XML_DIR}/module_items.xml"
            WORKING_DIRECTORY "${CMAKE_SOURCE_DIR}/gui/wxpython/tools"
            DEPENDS ALL_MODULES LIB_PYTHON grass_interface_dtd
            COMMENT "Generating headless module search index"
          )

          install(
            FILES
              "${MODULE_XML_DIR}/module_items.xml"
              "${CMAKE_SOURCE_DIR}/gui/wxpython/xml/module_items.dtd"
            DESTINATION "${GRASS_INSTALL_GUIDIR}/wxpython/xml"
          )
        endif()
      CMAKE
    end

    args = %W[
      -DPython3_EXECUTABLE=#{python_executable}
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

    # GRASS automatically adds this directory to PYTHONPATH during sessions.
    gisbase = lib/"grass#{version.major}#{version.minor}"
    (gisbase/"etc/python").install python_resources.children
  end

  test do
    (testpath/".grass8").mkpath
    ENV["GRASS_CONFIG_DIR"] = testpath/".grass8"
    ENV["LC_ALL"] = "C"
    ENV["PYTHONNOUSERSITE"] = "1"
    ENV.delete("PYTHONPATH")

    python = formula_opt_bin("python@3.15")/"python3.15"
    ENV["EXPECTED_GRASS_PYTHON"] = python

    # Verify startup without relying on the user's shell configuration.
    output = shell_output(
      "env PATH=/usr/bin:/bin:/usr/sbin:/sbin #{bin}/grass --version",
    )
    assert_match version.to_s, output

    # Coordinate reference system support.
    output = shell_output(
      "#{bin}/grass --tmp-project EPSG:4326 --exec g.proj -p",
    )
    assert_match "WGS 84", output

    (testpath/"test.py").write <<~'PYTHON'
      import os
      import sys
      from datetime import datetime

      import grass.script as gs
      import numpy as np
      from grass.script import array as garray
      from grass.pygrass.raster import RasterRow
      from grass.temporal.datetime_math import check_datetime_string

      # Verify the runtime Python interpreter.
      assert os.path.realpath(sys.executable) == os.path.realpath(
          os.environ["EXPECTED_GRASS_PYTHON"]
      )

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

      # Native PyGRASS raster access through ctypes.
      with RasterRow("sample") as raster:
          row = raster[0]
          assert int(row[0]) == 2
          assert int(row[9]) == 11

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

      # Dateutil-backed timestamp parsing with a timezone offset.
      timestamp = check_datetime_string("2026-01-01T12:00:00+01:00")
      assert isinstance(timestamp, datetime)
      assert timestamp.utcoffset().total_seconds() == 3600

      # Temporal GIS and SQLite-backed space-time datasets.
      gs.run_command(
          "r.mapcalc", expression="sample_next = sample + 1"
      )
      gs.run_command(
          "t.create",
          type="strds",
          output="series",
          temporaltype="absolute",
          title="Test series",
          description="Temporal integration test",
      )
      gs.run_command(
          "t.register",
          flags="i",
          type="raster",
          input="series",
          maps="sample,sample_next",
          start="2026-01-01",
          increment="1 day",
      )

      info = gs.parse_command(
          "t.info", flags="g", type="strds", input="series"
      )
      assert int(info["number_of_maps"]) == 2
      assert "2026-01-01" in info["start_time"]
      assert "2026-01-03" in info["end_time"]

      # Headless module discovery.
      modules = gs.read_command(
          "g.search.modules", flags="g", keyword="raster"
      ).splitlines()

      assert "r.mapcalc" in modules
      assert "r.univar" in modules
      assert "r.out.gdal" in modules

      # Colourized module discovery using termcolor.
      color_env = os.environ.copy()
      color_env.pop("NO_COLOR", None)
      color_env.pop("ANSI_COLORS_DISABLED", None)
      color_env["FORCE_COLOR"] = "1"

      colored = gs.read_command(
          "g.search.modules",
          flags="c",
          keyword="raster",
          env=color_env,
      )
      assert "r.mapcalc" in colored
      assert chr(27) + "[" in colored

      print("GRASS integration test passed")
    PYTHON

    output = shell_output(
      "#{bin}/grass --tmp-project EPSG:3857 --exec python3 #{testpath}/test.py",
    )

    assert_match "GRASS integration test passed", output
    assert_path_exists testpath/"sample.tif"
    assert_path_exists testpath/"volume.nc"

    output = shell_output("#{formula_opt_bin("netcdf")}/ncdump -h volume.nc")
    assert_match "dimensions:", output
    assert_match "variables:", output

    gisbase = lib/"grass#{version.major}#{version.minor}"
    assert_path_exists gisbase/"gui/wxpython/xml/module_items.xml"
    assert_path_exists gisbase/"gui/wxpython/xml/module_items.dtd"
  end
end
