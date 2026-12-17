#include <gmock/gmock.h>
#include <gtest/gtest.h>

#include "eodata_file.hpp"

#include "testhelper/pubfiles.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace
{

// The pub files are stored in Git LFS. A clone without LFS checks out these text pointers in their place.
const std::string LfsPointerPrefix = "version https://git-lfs";

void AssertValidPubFile(const std::string& filename, const std::string& magic)
{
    std::vector<std::uint8_t> content;
    ASSERT_TRUE(EODataFile::Read(filename, content))
        << "Could not read " << filename << ". Run etheos_test from {install_dir}/test after installing.";

    const std::string text(content.begin(), content.end());
    const bool isLfsPointer = text.rfind(LfsPointerPrefix, 0) == 0;
    ASSERT_FALSE(isLfsPointer)
        << filename << " is a Git LFS pointer, not a pub file. Run 'git lfs pull', then build and install again.";

    ASSERT_EQ(text.substr(0, magic.size()), magic) << filename << " doesn't start with " << magic;
}

class PubFilesEnvironment : public testing::Environment
{
public:
    void SetUp() override
    {
        AssertValidPubFile(TestEifFile, "EIF");
        AssertValidPubFile(TestEnfFile, "ENF");
        AssertValidPubFile(TestEsfFile, "ESF");
        AssertValidPubFile(TestEcfFile, "ECF");
    }
};

}

int main(int argc, char** argv)
{
    testing::InitGoogleMock(&argc, argv);
    testing::AddGlobalTestEnvironment(new PubFilesEnvironment);
    return RUN_ALL_TESTS();
}
