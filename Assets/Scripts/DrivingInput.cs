using UnityEngine;

namespace CityDrive
{
    // Shared touch state read by the vehicle physics controller.
    public static class DrivingInput
    {
        public static float Steer;
        public static bool Throttle;
        public static bool Brake;
        public static bool Handbrake;

        public static void Reset()
        {
            Steer = 0f;
            Throttle = Brake = Handbrake = false;
        }
    }
}
