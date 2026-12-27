namespace KS_Kunnskap.Tasks
{
    [Serializable]
    internal class DataHubIntegrityException : Exception
    {
        public DataHubIntegrityException()
        {
        }

        public DataHubIntegrityException(string? message) : base(message)
        {
        }

        public DataHubIntegrityException(string? message, Exception? innerException) : base(message, innerException)
        {
        }
    }
}