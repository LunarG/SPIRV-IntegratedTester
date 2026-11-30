// Copyright (c) 2026 LunarG, Inc.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

#include <fstream>
#include <iostream>
#include <sstream>
#include <string>

#include "effcee/effcee.h"

static bool read_file(const std::string& path, std::string& contents) {
    std::ifstream file(path);
    if (!file.is_open()) {
        std::cerr << "error: cannot open file '" << path << "'\n";
        return false;
    }
    std::ostringstream ss;
    ss << file.rdbuf();
    contents = ss.str();
    return true;
}

static void print_usage() {
    std::cerr << "usage: FileCheck [--input-file <input-file>] <check-file>\n"
                 "FileCheck reads the input from stdin if --input-file is not given.\n";
}

int main(int argc, char* argv[]) {
    std::string input_path;
    std::string check_path;

    for (int i = 1; i < argc; ++i) {
        std::string arg = argv[i];
        if (arg == "--input-file" && i + 1 < argc) {
            input_path = argv[++i];
        } else if (!arg.empty() && arg[0] != '-' && check_path.empty()) {
            check_path = arg;
        } else {
            std::cerr << "error: unknown argument '" << arg << "'\n";
            print_usage();
            return 1;
        }
    }

    if (check_path.empty()) {
        print_usage();
        return 1;
    }

    std::string input_contents;
    std::string check_contents;

    if (input_path.empty()) {
        std::ostringstream ss;
        ss << std::cin.rdbuf();
        input_contents = ss.str();
    } else if (!read_file(input_path, input_contents)) {
        return 1;
    }
    if (!read_file(check_path, check_contents)) return 1;

    const std::string input_name = input_path.empty() ? "<stdin>" : input_path;
    auto result = effcee::Match(input_contents, check_contents,
                                effcee::Options().SetChecksName(check_path).SetInputName(input_name));

    if (result) {
        return 0;
    }

    switch (result.status()) {
        case effcee::Result::Status::NoRules:
            std::cerr << "error: no CHECK rules found in '" << check_path << "'\n";
            break;
        case effcee::Result::Status::Fail:
            std::cerr << result.message() << "\n";
            break;
        default:
            break;
    }
    return 1;
}
