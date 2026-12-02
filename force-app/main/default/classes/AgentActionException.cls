/**
 * Thrown when an agent action cannot complete for a reason the agent should
 * explain to the user, rather than retry. Messages are written to be safe to
 * surface verbatim: no record ids, no stack detail, no internal field names.
 */
public class AgentActionException extends Exception {}
