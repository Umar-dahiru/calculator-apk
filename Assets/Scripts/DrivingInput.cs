using UnityEngine;
using UnityEngine.EventSystems;

namespace CityDrive
{
    // Shared touch state. HoldButton sets values while a finger is down.
    public static class DrivingInput
    {
        public static float Steer;
        public static bool Throttle;
        public static bool Brake;
        public static bool Handbrake;
        public static void Reset() { Steer = 0f; Throttle = Brake = Handbrake = false; }
    }

    public sealed class HoldButton : MonoBehaviour, IPointerDownHandler, IPointerUpHandler, IPointerExitHandler
    {
        public enum ActionType { Left, Right, Throttle, Brake, Handbrake }
        public ActionType action;
        public void OnPointerDown(PointerEventData e) => Set(true);
        public void OnPointerUp(PointerEventData e) => Set(false);
        public void OnPointerExit(PointerEventData e) => Set(false);
        void OnDisable() => Set(false);
        void Set(bool pressed)
        {
            switch (action)
            {
                case ActionType.Left: DrivingInput.Steer = pressed ? -1f : (DrivingInput.Steer < 0 ? 0 : DrivingInput.Steer); break;
                case ActionType.Right: DrivingInput.Steer = pressed ? 1f : (DrivingInput.Steer > 0 ? 0 : DrivingInput.Steer); break;
                case ActionType.Throttle: DrivingInput.Throttle = pressed; break;
                case ActionType.Brake: DrivingInput.Brake = pressed; break;
                case ActionType.Handbrake: DrivingInput.Handbrake = pressed; break;
            }
        }
    }
}
