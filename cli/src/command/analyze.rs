// SPDX-License-Identifier: MIT
// Copyright 2026 John Harwell, All rights reserved.
/*!
 * Implementation of the analyze command.
 */

// Imports
use clap;
use log::debug;

use crate::cmake;
use crate::preset;
use crate::runner;
use crate::utils;

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------
#[derive(clap::Parser, Debug)]
pub struct AnalyzeArgs {
    /// The tool to use. Defaults to running all available tools.
    #[command(subcommand)]
    pub tool: Option<Tool>,

    /// Parallel job count. Defaults to the # of logical CPUs.
    #[arg(short = 'j', long, default_value_t = utils::num_cpus())]
    pub jobs: u32,

    /// Attempt to apply fixes using the {clang-tidy,clang-check} tools, if they
    /// are run. Ignored for other tools.
    #[arg(long)]
    pub fix: bool,

    /// Continue building after errors.
    #[arg(short = 'k', long, global = true)]
    pub keep_going: bool,

    #[command(flatten)]
    pub configure: cmake::ConfigureArgs,

    /// Run the build in verbose mode, printing build commands
    #[arg(short, long, global = true)]
    pub verbose: bool,
}

#[derive(clap::Subcommand, Debug)]
pub enum Tool {
    ClangTidy,
    ClangCheck,
    Cppcheck,
}

pub fn run(ctx: &runner::Context, args: AnalyzeArgs) -> anyhow::Result<()> {
    if args.fix {
        match args.tool {
            Some(Tool::ClangTidy) => run_target(ctx, &args, "fix-clang-tidy"),
            Some(Tool::ClangCheck) => run_target(ctx, &args, "fix-clang-check"),
            Some(Tool::Cppcheck) => anyhow::bail!("cppcheck has no fix target"),
            None => run_target(ctx, &args, "fix"),
        }
    } else {
        match args.tool {
            Some(Tool::ClangTidy) => run_target(ctx, &args, "analyze-clang-tidy"),
            Some(Tool::ClangCheck) => run_target(ctx, &args, "analyze-clang-check"),
            Some(Tool::Cppcheck) => run_target(ctx, &args, "analyze-cppcheck"),
            None => run_target(ctx, &args, "analyze"),
        }
    }
}

pub fn run_target(ctx: &runner::Context, args: &AnalyzeArgs, target: &str) -> anyhow::Result<()> {
    preset::ensure_project_root(ctx)?;
    let preset = preset::resolve(ctx, Some("analyze"))?;

    debug!("Begin");

    let bdir = cmake::ensure_binary_dir(&preset)?;

    cmake::ensure_configured(&ctx, &preset, &bdir, &args.configure)?;

    if !ctx.dry_run {
        cmake::ensure_libra_feature_enabled(ctx, &preset, &bdir, "LIBRA_ANALYSIS")?;

        match cmake::target_status(target, &preset, &bdir)? {
            cmake::TargetStatus::Unavailable(reason) => {
                anyhow::bail!(
                    "Analysis target {} does not exist! Reason: {}",
                    &target,
                    reason
                );
            }
            cmake::TargetStatus::Available => {}
        }
    }

    let mut cmd = cmake::base_build(&preset);

    cmd.args(["--target", target, "--parallel", &args.jobs.to_string()]);

    // --verbose is a cmake --build option, so it must come before the "--"
    // that with_keep_going() adds for the native tool.
    if args.verbose {
        cmd.arg("--verbose");
    }
    if args.keep_going {
        cmd = cmake::with_keep_going(cmd, &preset)?;
    }

    ctx.run(&mut cmd)?;
    Ok(())
}
