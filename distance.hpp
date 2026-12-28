#pragma once

#include <cstddef>
#include <string>

class Distance {
public:
    std::size_t operator()(const std::string& s1, const std::string& s2);
    std::size_t compute(const std::string& s1, const std::string& s2);
};

