using UnityEngine;
using UnityEngine.EventSystems;

namespace CityDrive
{
    // Pointer-down controls remain active until the finger is lifted or leaves the button.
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
                case ActionType.Left:
                    DrivingInput.Steer = pressed ? -1f : (DrivingInput.Steer < 0 ? 0 : DrivingInput.Steer);
                    break;
                case ActionType.Right:
                    DrivingInput.Steer = pressed ? 1f : (DrivingInput.Steer > 0 ? 0 : DrivingInput.Steer);
                    break;
                case ActionType.Throttle: DrivingInput.Throttle = pressed; break;
                case ActionType.Brake: DrivingInput.Brake = pressed; break;
                case ActionType.Handbrake: DrivingInput.Handbrake = pressed; break;
            }
        }
    }
}
