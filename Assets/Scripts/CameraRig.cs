using UnityEngine;

namespace CityDrive
{
    public sealed class CameraRig : MonoBehaviour
    {
        public enum View { Chase, Hood, Cockpit }
        public Transform target;
        public CarController car;
        public View view = View.Chase;
        Vector3 velocity;
        Camera cam;
        void Start() { cam = GetComponent<Camera>(); if (!cam) cam = Camera.main; }
        void LateUpdate()
        {
            if (!target || !car) return;
            Vector3 offset;
            Vector3 look;
            switch (view)
            {
                case View.Hood: offset = new Vector3(0, 1.55f, 1.15f); look = target.position + target.forward * 18f + Vector3.up * 1.2f; break;
                case View.Cockpit: offset = new Vector3(0, 1.15f, .18f); look = target.position + target.forward * 22f + Vector3.up * 1f; break;
                default: offset = new Vector3(0, 5.2f, -9.4f); look = target.position + target.forward * 5f + Vector3.up * 1.1f; break;
            }
            Vector3 desired = target.TransformPoint(offset);
            transform.position = Vector3.SmoothDamp(transform.position, desired, ref velocity, view == View.Chase ? .16f : .07f);
            Quaternion aim = Quaternion.LookRotation(look - transform.position, Vector3.up);
            float lean = -car.Steering * Mathf.Lerp(1.4f, 4f, Mathf.Clamp01(car.SpeedKph / 100f)) - car.LateralG * 1.25f;
            transform.rotation = Quaternion.Slerp(transform.rotation, aim * Quaternion.Euler(0, 0, lean), Time.deltaTime * 4.5f);
        }
        public void CycleView() => view = (View)(((int)view + 1) % 3);
    }
}
