"""Personal Discord integration for nanobot 0.5.0."""

import asyncio
import json
import os
from pathlib import Path
from typing import ClassVar

from nanobot.agent.tools.base import Tool, ToolResult
from nanobot.agent.tools.registry import ToolRegistry
from nanobot.bus.events import InboundMessage


def with_coding(tools: ToolRegistry, message: InboundMessage | None) -> ToolRegistry:
    # Keep tool results local to one turn, including concurrent Discord chats.
    if (
        message is None
        or message.channel != "discord"
        or not message.is_user_input
        or message.sender_id != os.environ.get("NANOBOT_OWNER")
        or "claude_code" in tools.disabled_names
    ):
        return tools
    scoped = ToolRegistry()
    for name in tools.tool_names:
        tool = tools.get(name)
        if tool is not None:
            scoped.register(tool)
    scoped.register(ClaudeCode())
    return scoped


class ClaudeCode(Tool):
    name = "claude_code"
    description = (
        "Delegate personal coding tasks to Claude Code in the separate coding directory. "
        "Can read and edit project files, cannot run shell commands. "
        "Use sonnet normally, opus for difficult tasks. Never include credentials."
    )
    parameters: ClassVar[dict] = {
        "type": "object",
        "properties": {
            "task": {"type": "string", "minLength": 1},
            "model": {"type": "string", "enum": ["sonnet", "opus"]},
        },
        "required": ["task"],
        "additionalProperties": False,
    }

    def __init__(self) -> None:
        self.models_used: set[str] = set()

    async def _run(self, *args: str, prompt: str = "") -> dict:
        home = Path.home()
        proc = await asyncio.create_subprocess_exec(
            os.environ["NANOBOT_CLAUDE"],
            *args,
            cwd=Path.home() / "coding",
            env={"HOME": str(home), "PATH": os.environ["PATH"], "LANG": "C.UTF-8"},
            stdin=asyncio.subprocess.PIPE,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL,
        )
        try:
            async with asyncio.timeout(600):
                data, _ = await proc.communicate(prompt.encode())
        finally:
            if proc.returncode is None:
                proc.kill()
                await proc.wait()
        if proc.returncode and not data:
            raise RuntimeError("Claude Code exited unsuccessfully")
        result = json.loads(data)
        if not isinstance(result, dict):
            raise TypeError("Invalid Claude Code response")
        if proc.returncode and not result.get("is_error") and "loggedIn" not in result:
            raise RuntimeError("Claude Code exited unsuccessfully")
        return result

    async def execute(self, task: str, model: str = "sonnet") -> str:
        if model not in ("sonnet", "opus"):
            return ToolResult.error("Unsupported Claude Code model")
        try:
            auth = await self._run("auth", "status", "--json")
            if (
                not auth.get("loggedIn")
                or auth.get("authMethod") != "claude.ai"
                or auth.get("subscriptionType") != "pro"
            ):
                return ToolResult.error("Personal Claude Pro login required")
            result = await self._run(
                "-p",
                "--model",
                model,
                "--output-format",
                "json",
                "--restricted",
                "--strict-mcp-config",
                "--no-session-persistence",
                "--permission-mode",
                "acceptEdits",
                "--tools",
                "Read,Glob,Grep,Edit,Write",
                prompt=task,
            )
        except (OSError, RuntimeError, TypeError, ValueError) as exc:
            return ToolResult.error(
                f"Claude Code failed ({type(exc).__name__}). Check the personal Claude Pro login."
            )
        self.models_used.update(result.get("modelUsage") or {})
        if result.get("is_error") or not result.get("result"):
            return ToolResult.error("Claude Code did not complete the task")
        return result["result"]
