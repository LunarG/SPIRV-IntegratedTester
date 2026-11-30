# Copyright (c) 2026 LunarG, Inc.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# The lit configuration of the test suite. The generated lit.site.cfg.py in the
# build folder sets config.sit_tools and then loads this file.

import os
import shlex

import lit.formats

# Without the site configuration of a build, this suite has no tool paths. lit
# loads this file directly if you run it on a source path without bin/lit.
if not hasattr(config, "sit_tools"):
    lit_config.fatal(
        "The site configuration of a build is not loaded. "
        "Run lit through <build>/bin/lit, or run lit on <build>/tests."
    )

config.name = "SPIRV-IntegratedTester"
# The internal shell of lit runs the RUN lines. lit 23 does not accept
# execute_external=True.
config.test_format = lit.formats.ShTest()
config.test_source_root = os.path.dirname(__file__)

# Test files, by extension. The list includes the bare stage extensions of
# glslang, because glslang gets the shader stage from them. The list does not
# include ".spvasm". A test in SPIR-V assembly needs a %spirv_as substitution,
# and this configuration does not supply one.
config.suffixes = [
    ".glsl", ".hlsl", ".slang",
    ".vert", ".tesc", ".tese", ".geom", ".frag", ".comp",
    ".mesh", ".task",
    ".rgen", ".rint", ".rahit", ".rchit", ".rmiss", ".rcall",
]

# Each tool substitution is the path of the tool, and nothing more. A test
# writes all of its flags in its RUN lines. lit applies the replacement text
# as a regular expression, so the path gets forward slashes and quotes.
for name, path in config.sit_tools.items():
    if path:
        config.substitutions.append((name, shlex.quote(path.replace("\\", "/"))))

for name in ("%spirv_dis", "%check"):
    if not config.sit_tools[name]:
        lit_config.fatal(f"The path for {name} is empty. Configure the build again.")

# A feature for each compiler that CMake found. Each shader test names its
# compiler in a REQUIRES line. lit does not run a test without its feature.
for feature, name in (("slangc", "%slangc"), ("glslang", "%glslang"), ("dxc", "%dxc")):
    if config.sit_tools[name]:
        config.available_features.add(feature)
