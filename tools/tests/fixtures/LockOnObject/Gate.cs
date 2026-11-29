namespace LockOnObject;

// Microsoft's managed threading page: a dedicated System.Threading.Lock with the lock statement (IDE0330).
internal static class Gate
{
    private static readonly object s_gate = new();
    private static int s_count;

    internal static int Add()
    {
        lock (s_gate)
        {
            return ++s_count;
        }
    }
}
