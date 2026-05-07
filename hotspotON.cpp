#include <winrt/base.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Networking.Connectivity.h>
#include <winrt/Windows.Networking.NetworkOperators.h>
#include <windows.h>
#include <thread>
#include <chrono>

using namespace winrt;
using namespace Windows::Networking::Connectivity;
using namespace Windows::Networking::NetworkOperators;
using namespace std::chrono_literals;

static bool isFatalError(hresult const& hr)
{
    switch (static_cast<uint32_t>(hr))
    {
        case 0x80070005: // E_ACCESSDENIED
        case 0x800704DD: // NOT_CAPABLE
        case 0x80004005: // E_FAIL
            return true;
        default:
            return false;
    }
}

int WINAPI WinMain(HINSTANCE, HINSTANCE, LPSTR, int)
{
    init_apartment(apartment_type::multi_threaded);

    try
    {
        auto profile = NetworkInformation::GetInternetConnectionProfile();
        if (!profile) return 1;

        auto manager = NetworkOperatorTetheringManager::CreateFromConnectionProfile(profile);
        if (!manager) return 1;

        constexpr auto SLEEP           = 300ms;
        constexpr auto VERIFY_DELAY    = 400ms;
        constexpr auto START_STABILIZE = 1800ms;
        constexpr int  MAX_ATTEMPTS    = 8;
        constexpr int  TIMEOUT_SEC     = 20;

        auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(TIMEOUT_SEC);
        int attempts = 0;

        while (std::chrono::steady_clock::now() < deadline)
        {
            auto state = manager.TetheringOperationalState();

            // Confirm ON state (avoid transient false positives)
            if (state == TetheringOperationalState::On)
            {
                std::this_thread::sleep_for(250ms);
                if (manager.TetheringOperationalState() == TetheringOperationalState::On)
                    return 0;
            }

            if (state == TetheringOperationalState::InTransition)
            {
                std::this_thread::sleep_for(SLEEP);
                continue;
            }

            if (state != TetheringOperationalState::Off)
            {
                std::this_thread::sleep_for(SLEEP);
                continue;
            }

            if (attempts++ >= MAX_ATTEMPTS)
                return 1;

            try
            {
                auto result = manager.StartTetheringAsync().get();
                if (result.Status() != TetheringOperationStatus::Success)
                {
                    std::this_thread::sleep_for(1s);
                    continue;
                }

                std::this_thread::sleep_for(START_STABILIZE);

                bool success = false;
                for (int i = 0; i < 8; ++i)
                {
                    auto verify = manager.TetheringOperationalState();
                    if (verify == TetheringOperationalState::On)
                    {
                        success = true;
                        break;
                    }
                    if (verify == TetheringOperationalState::Off)
                        break; // Hard crash back to OFF, break verification to retry

                    std::this_thread::sleep_for(VERIFY_DELAY);
                }

                if (success)
                    return 0;
            }
            catch (hresult_error const& e)
            {
                if (isFatalError(e.code()))
                    return 1;
                std::this_thread::sleep_for(2s);
            }
        }

        return 1;
    }
    catch (...)
    {
        return 1;
    }
}